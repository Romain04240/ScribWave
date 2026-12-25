"""Verify ScribWave's release tools and update metadata fail closed in public-source builds."""
import json
import io
import os
import plistlib
import subprocess
import sys
import tempfile
from contextlib import redirect_stdout
from types import SimpleNamespace
from unittest.mock import patch
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
with (ROOT / "Resources/Info.plist").open("rb") as stream:
    manifest = plistlib.load(stream)

assert manifest["CFBundleIdentifier"] == "fr.blancconseil.scribwave"
assert manifest["CFBundleExecutable"] == "ScribWave"
assert manifest["CFBundleIconFile"] == "AppIcon"
assert manifest["CFBundleShortVersionString"] == (ROOT / "VERSION").read_text().strip()
assert int(manifest["CFBundleVersion"]) > 0
for key in ("ScribWaveUpdatesEnabled", "SUEnableAutomaticChecks", "SUAutomaticallyUpdate",
            "SUAllowsPackageUpdates", "SUEnableSystemProfiling"):
    assert manifest[key] is False, key
for key in ("SUVerifyUpdateBeforeExtraction", "SURequireSignedFeed"):
    assert manifest[key] is True, key
assert manifest["SUSignedFeedFailureExpirationInterval"] == 0
for key in ("SUFeedURL", "SUPublicEDKey", "SUPublicDSAKeyFile", "CFBundleURLTypes"):
    assert key not in manifest, key
assert not any("telemetry" in key.lower() for key in manifest)

def cli(*args, overrides=None):
    environment = {
        **os.environ,
        "SCRIBWAVE_SIGN_IDENTITY": "Developer ID Application: Synthetic (TESTTEAM01)",
        "SCRIBWAVE_NOTARY_PROFILE": "Synthetic-Profile",
        **(overrides or {}),
    }
    return subprocess.run(["/bin/bash", "scripts/release.sh", *args], cwd=ROOT, env=environment,
                          capture_output=True, text=True, check=False)


assert cli().returncode != 0
assert cli("--preflight", "/tmp/example").returncode != 0
updater = subprocess.run(["/bin/bash", "scripts/test-update.sh"], cwd=ROOT, capture_output=True, text=True)
assert updater.returncode == 1 and "disabled" in updater.stderr

sys.path.insert(0, str(ROOT / "scripts"))
import release

with tempfile.TemporaryDirectory() as folder:
    root = Path(folder)
    app = root / "ScribWave.app"
    (app / "Contents").mkdir(parents=True)
    info = app / "Contents/Info.plist"
    info.write_bytes(plistlib.dumps({**manifest, "CFBundleIdentifier": "example.wrong"}))
    report = root / "report.json"
    approval = root / "qualification.json"
    source = root / "source.tar.gz"
    inputs = ("--app", str(app), "--qualification", str(approval), "--packaging-report", str(report),
              "--corresponding-source", str(source))

    for identity in ("-", "Apple Development: Synthetic (TESTTEAM01)", "Developer ID Installer: Synthetic (TESTTEAM01)"):
        result = cli("--preflight", *inputs, overrides={"SCRIBWAVE_SIGN_IDENTITY": identity})
        assert result.returncode == 1 and "Set SCRIBWAVE_SIGN_IDENTITY" in result.stderr
        assert "Synthetic" not in result.stdout + result.stderr
    result = cli("--preflight", *inputs, overrides={"SCRIBWAVE_NOTARY_PROFILE": ""})
    assert result.returncode == 1 and "Set SCRIBWAVE_NOTARY_PROFILE" in result.stderr

    result = cli("--preflight", *inputs)
    assert result.returncode == 1 and "Unexpected ScribWave bundle identity" in result.stderr
    result = cli("--sign-and-notarize", *inputs, "--output-dir", str(root / "signed"))
    assert result.returncode == 1 and "Unexpected ScribWave bundle identity" in result.stderr
    assert not (root / "signed").exists()

    info.write_bytes(plistlib.dumps({**manifest, "CFBundleShortVersionString": "0.0.0", "CFBundleVersion": "1"}))
    result = cli("--preflight", *inputs)
    assert result.returncode == 1 and "versioned release checkout" in result.stderr

    revision = "f" * 40
    inventory = {"architecture": "arm64", "files": {},
                 "buildProvenance": {"sourceCommit": revision, "configuration": "release"}}
    report.write_text(json.dumps(inventory))
    source.write_bytes(b"Synthetic source material")
    reviewed = {"sourceCommit": revision, "packagingReportSHA256": release.packaging.digest(report),
                "correspondingSourceSHA256": release.packaging.digest(source),
                "targetedTestsPassed": True, "desktopQualificationPassed": True, "correspondingSourceReviewed": True}
    approval.write_text(json.dumps(reviewed))
    args = SimpleNamespace(app=app, packaging_report=report, qualification=approval,
                           corresponding_source=source, output_dir=root / "signed", signed_channel=None)
    with patch.object(release, "run", side_effect=[SimpleNamespace(stdout=revision.encode()),
                                                  SimpleNamespace(stdout=b"")]):
        assert release.check_approval(args, inventory) == reviewed
    # A reviewer can update a declaration, but cannot relabel an earlier build's embedded receipt.
    other_revision = "e" * 40
    approval.write_text(json.dumps({**reviewed, "sourceCommit": other_revision}))
    with patch.object(release, "run", side_effect=[SimpleNamespace(stdout=other_revision.encode()),
                                                  SimpleNamespace(stdout=b"")]):
        try:
            release.check_approval(args, inventory)
        except release.ReleaseError as error:
            assert "lacks release build provenance" in str(error)
        else:
            raise AssertionError("A stale build passed the pre-signing gate on a different commit")
    with patch.object(sys, "argv", ["release.py", "--preflight", *inputs]), \
         patch.object(release, "signing_config", return_value=("Synthetic", "TESTTEAM01", "Synthetic-Profile")), \
         patch.object(release, "check_bundle", return_value=("0.1.0", "2")), \
         patch.object(release, "check_approval", return_value=reviewed), \
         patch.object(release.packaging, "audit_bundle", return_value=inventory), \
         patch.object(release, "run", side_effect=AssertionError("Preflight must not invoke Apple tools")), \
         redirect_stdout(io.StringIO()) as stdout:
        assert release.main() == 0
        assert "Preflight passed" in stdout.getvalue()
    for bad_approval in ({"desktopQualificationPassed": 1}, {"correspondingSourceSHA256": "0" * 64},
                         {"packagingReportSHA256": "0" * 64}, {"sourceCommit": "0" * 40}):
        approval.write_text(json.dumps({**reviewed, **bad_approval}))
        with patch.object(release, "run", side_effect=[SimpleNamespace(stdout=revision.encode()),
                                                      SimpleNamespace(stdout=b"")]):
            try:
                release.check_approval(args, inventory)
            except release.ReleaseError:
                pass
            else:
                raise AssertionError("Unapproved candidate passed qualification")

    def synthetic_tool(label, *command, **kwargs):
        if label == "Candidate copy":
            Path(command[-1]).mkdir()
        elif label == "Notarization archive":
            Path(command[-1]).write_bytes(b"Synthetic upload")
        elif label == "Notarization submission":
            return SimpleNamespace(stdout=b'{"status":"Invalid"}')
        elif label != "Developer ID signing":
            raise AssertionError(f"Unexpected stage after rejection: {label}")

    with patch.object(release, "resolve_identity", return_value="0" * 40), \
         patch.object(release, "run", side_effect=synthetic_tool) as tool, \
         patch.object(release, "verify_signature"), \
         patch.object(release.packaging, "audit_bundle", return_value=inventory):
        try:
            release.sign_and_notarize(args, {}, inventory, reviewed, "0.1.0", "2",
                                      "Synthetic", "TESTTEAM01", "Synthetic-Profile")
        except release.ReleaseError as error:
            assert "accepted notarization" in str(error)
        else:
            raise AssertionError("A failed notarization finalized a release")
        first_signed = [call.args for call in tool.call_args_list if call.args[0] == "Developer ID signing"]
        assert [call[call.index("--identifier") + 1] for call in first_signed] == [identifier for _, identifier in release.TARGETS]
        assert all("--timestamp" in call and "runtime" in call for call in first_signed)
        assert all("--entitlements" not in call for call in first_signed[:-1])
        assert "--entitlements" in first_signed[-1]
        assert not args.output_dir.exists()

before = {"files": {"Contents/MacOS/ScribWave": {"sha256": "original", "architectures": ["arm64"]},
                    "Contents/Resources/example": {"sha256": "original resource"}}}
after = {"files": {
    **before["files"],
    "Contents/MacOS/ScribWave": {"sha256": "signed", "architectures": ["arm64"]},
    "Contents/_CodeSignature/CodeResources": {"sha256": "seal"},
}}
release.check_signed_payload(before, after, {})
after["files"]["Contents/Resources/example"] = {"sha256": "unexpected resource"}
try:
    release.check_signed_payload(before, after, {})
except release.ReleaseError:
    pass
else:
    raise AssertionError("Unexpected signed payload passed inventory verification")

print("ScribWave release gate, qualification checks and synthetic signing order verified.")
