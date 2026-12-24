"""Verify ScribWave's release tools and update metadata fail closed in public-source builds."""
import plistlib
import subprocess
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

for command in (["scripts/release.sh"], ["scripts/release.sh", "--setup-notary"], ["scripts/test-update.sh"]):
    result = subprocess.run(["/bin/bash", *command], cwd=ROOT, capture_output=True, text=True)
    assert result.returncode == 1 and "disabled" in result.stderr, command

print("ScribWave identity and inactive release configuration verified.")
