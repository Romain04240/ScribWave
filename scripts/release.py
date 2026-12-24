# SPDX-License-Identifier: GPL-3.0-only
"""Private release preparation behind scripts/release.sh."""

import argparse
import hashlib
import json
import os
import plistlib
import re
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

import packaging
import release_updates

ROOT = packaging.ROOT
BUNDLE_ID = "fr.blancconseil.scribwave"
SPARKLE = Path("Contents/Frameworks/Sparkle.framework")
LLAMA = Path("Contents/Frameworks/llama.framework")
UPDATER = SPARKLE / "Versions/B/Updater.app"
AUTOUPDATE = SPARKLE / "Versions/B/Autoupdate"
TARGETS = (
    (AUTOUPDATE, "org.sparkle-project.Sparkle.Autoupdate"),
    (UPDATER, "org.sparkle-project.Sparkle.Updater"),
    (SPARKLE, "org.sparkle-project.Sparkle"),
    (LLAMA, "org.ggml.llama"),
    (Path("."), BUNDLE_ID),
)
APP_ENTITLEMENTS = {
    "com.apple.security.automation.apple-events": True,
    "com.apple.security.device.audio-input": True,
    "com.apple.security.personal-information.calendars": True,
}
SIGNING_FILES = {
    "Contents/_CodeSignature/CodeResources",
    "Contents/CodeResources",  # An app ticket can be stapled here.
    str(SPARKLE / "Versions/B/_CodeSignature/CodeResources"),
    str(UPDATER / "Contents/_CodeSignature/CodeResources"),
    str(LLAMA / "Versions/A/_CodeSignature/CodeResources"),
}


class ReleaseError(Exception):
    pass


def run(label, *args, timeout=300):
    # Apple tool output can contain identity/profile metadata. Do not emit it.
    try:
        result = subprocess.run(args, capture_output=True, check=True, timeout=timeout,
                                env={**os.environ, "LC_ALL": "C"})
    except (OSError, subprocess.CalledProcessError, subprocess.TimeoutExpired):
        raise ReleaseError(f"{label} failed. No release output was finalized.") from None
    return result


def signing_config():
    name = os.environ.get("SCRIBWAVE_SIGN_IDENTITY", "")
    identity = re.fullmatch(r"Developer ID Application: [^\x00-\x1f\x7f]+ \(([A-Z0-9]{10})\)", name)
    if not identity:
        raise ReleaseError("Set SCRIBWAVE_SIGN_IDENTITY to the full Developer ID Application identity.")
    profile = os.environ.get("SCRIBWAVE_NOTARY_PROFILE", "")
    if not re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9._ -]{0,79}", profile):
        raise ReleaseError("Set SCRIBWAVE_NOTARY_PROFILE to an existing notarytool profile name.")
    return name, identity[1], profile


def read_plist(file):
    with file.open("rb") as stream:
        return plistlib.load(stream)


def check_bundle(app, signed_channel=None, require_updates=False):
    if app.name != "ScribWave.app" or app.is_symlink():
        raise ReleaseError("The candidate must be a ScribWave.app directory.")
    info = read_plist(app / "Contents/Info.plist")
    if (info.get("CFBundleIdentifier") != BUNDLE_ID or info.get("CFBundleExecutable") != "ScribWave"
            or info.get("CFBundlePackageType") != "APPL"):
        raise ReleaseError("Unexpected ScribWave bundle identity.")
    version = info.get("CFBundleShortVersionString", "")
    build = info.get("CFBundleVersion", "")
    source_info = read_plist(ROOT / "Resources/Info.plist")
    if (not isinstance(version, str) or not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", version)
            or version == "0.0.0" or version != (ROOT / "VERSION").read_text().strip()
            or not isinstance(build, str) or not re.fullmatch(r"[1-9][0-9]*", build)
            or int(build) < 2 or build != source_info.get("CFBundleVersion")):
        raise ReleaseError("The bundle must match the versioned release checkout and use a build above 1.")
    release_updates.check_info(info, enabled=signed_channel is not None)
    if require_updates and signed_channel is None:
        raise ReleaseError("Distribution requires an effective signed ScribWave update channel.")
    if signed_channel is not None:
        expected = release_updates.activation_settings(signed_channel)
        if any(info.get(key) != value for key, value in expected.items()):
            raise ReleaseError("The candidate does not match the verified signed channel.")
    for bundle, revision, bundle_id, executable in (
        (SPARKLE, "B", "org.sparkle-project.Sparkle", "Sparkle"),
        (LLAMA, "A", "org.ggml.llama", "llama"),
    ):
        root = app / bundle / "Versions"
        if (root / "Current").readlink() != Path(revision):
            raise ReleaseError("Unexpected current framework version.")
        nested = read_plist(root / revision / "Resources/Info.plist")
        if nested.get("CFBundleIdentifier") != bundle_id or nested.get("CFBundleExecutable") != executable:
            raise ReleaseError("Unexpected framework bundle identity.")
        if (signed_channel is not None and bundle == SPARKLE
                and nested.get("CFBundleShortVersionString") != "2.11.1"):
            raise ReleaseError("Distribution requires the qualified Sparkle 2.11.1 framework.")
    nested = read_plist(app / UPDATER / "Contents/Info.plist")
    if nested.get("CFBundleIdentifier") != TARGETS[1][1] or nested.get("CFBundleExecutable") != "Updater":
        raise ReleaseError("Unexpected Sparkle Updater bundle identity.")
    return version, build


def check_approval(args, before):
    report = args.packaging_report
    sources = args.corresponding_source
    if (any(file.is_symlink() or not file.is_file() for file in (report, sources, args.qualification))
            or not sources.name.endswith(".tar.gz")):
        raise ReleaseError("Provide the review record, original packaging report and source tar.gz as regular files.")
    git = ("/usr/bin/git", "--no-optional-locks", "-C", str(ROOT))
    revision = run("Source revision check", *git, "rev-parse", "HEAD").stdout.decode().strip()
    if run("Checkout cleanliness check", *git, "status", "--porcelain").stdout:
        raise ReleaseError("Release qualification requires a clean checkout.")
    provenance = before.get("buildProvenance")
    if (not provenance or provenance["sourceCommit"] != revision or provenance["configuration"] != "release"):
        raise ReleaseError("Candidate lacks release build provenance for this checkout.")
    report_bytes = report.read_bytes()
    if json.loads(report_bytes) != before:
        raise ReleaseError("Candidate contents differ from the reviewed packaging report.")
    approval = json.loads(args.qualification.read_text())
    reviewed = {
        "sourceCommit": revision,
        "packagingReportSHA256": hashlib.sha256(report_bytes).hexdigest(),
        "correspondingSourceSHA256": packaging.digest(sources),
        "targetedTestsPassed": True,
        "desktopQualificationPassed": True,
        "correspondingSourceReviewed": True,
    }
    if args.signed_channel is not None:
        info = read_plist(args.app / "Contents/Info.plist")
        reviewed["signedChannelSHA256"] = info["ScribWaveSignedChannelSHA256"]
    if not isinstance(approval, dict) or any(
        type(approval.get(key)) is not type(value) or approval[key] != value
        for key, value in reviewed.items()
    ):
        raise ReleaseError("Review record does not approve this exact candidate and source archive.")
    return reviewed


def resolve_identity(name):
    identities = run("Developer ID lookup", "/usr/bin/security", "find-identity", "-v", "-p", "codesigning")
    matches = re.findall(r'^\s*\d+\) ([0-9A-Fa-f]{40}) "' + re.escape(name) + r'"\s*$',
                         identities.stdout.decode(), re.MULTILINE)
    if len(matches) != 1:
        raise ReleaseError("The selected Developer ID Application identity is unavailable or ambiguous.")
    return matches[0]


def verify_signature(app, name, team):
    run("Sealed application verification", "/usr/bin/codesign", "--verify", "--deep", "--strict", str(app))
    for relative, identifier in TARGETS:
        target = str(app / relative)
        fields = run("Signing metadata verification", "/usr/bin/codesign", "--display", "--verbose=4",
                     target).stderr.decode().splitlines()
        if (f"TeamIdentifier={team}" not in fields or f"Identifier={identifier}" not in fields
                or f"Authority={name}" not in fields or not any(line.startswith("Timestamp=") for line in fields)
                or not any("flags=" in line and "(runtime)" in line for line in fields)):
            raise ReleaseError("A signed target lacks the expected identifier, team, timestamp or runtime.")
        data = run("Entitlements verification", "/usr/bin/codesign", "--display", "--entitlements", ":-",
                   target).stdout
        expected = APP_ENTITLEMENTS if relative == Path(".") else {}
        if (plistlib.loads(data) if data else {}) != expected:
            raise ReleaseError("A signed target has unexpected entitlements.")


def check_signed_payload(before, after, framework_binaries):
    # Signing can change reviewed Mach-O hashes and add its own seal files.
    native = {"Contents/MacOS/ScribWave", *(f"Contents/Frameworks/{item}" for item in framework_binaries)}

    def comparable(report):
        return {name: {key: value for key, value in entry.items() if key != "sha256" or name not in native}
                for name, entry in report["files"].items() if name not in SIGNING_FILES}

    if before.get("buildProvenance") != after.get("buildProvenance") or comparable(before) != comparable(after):
        raise ReleaseError("Signed payload differs from the reviewed unsigned inventory.")


def write_json(path, data):
    path.write_text(json.dumps(data, indent=2, sort_keys=True) + "\n")


def sign_and_notarize(args, manifest, before, reviewed, version, build, name, team, profile):
    output = args.output_dir.absolute()
    if (output.exists() or output.is_symlink()
            or output.parent.resolve().is_relative_to(args.app.resolve())):
        raise ReleaseError("Choose a new output directory outside the candidate app.")
    identity = resolve_identity(name)
    with tempfile.TemporaryDirectory(prefix=".scribwave-release-", dir=output.parent) as temporary:
        work = Path(temporary)
        result = work / "result"
        result.mkdir(mode=0o700)
        app = work / "ScribWave.app"
        run("Candidate copy", "/usr/bin/ditto", str(args.app), str(app))
        if packaging.audit_bundle(manifest, app, "arm64") != before:
            raise ReleaseError("Staged app changed after preflight.")
        for item in (app, *app.rglob("*")):
            if not item.is_symlink():
                item.chmod(item.stat().st_mode | 0o200)

        stem = f"ScribWave-{version}-build{build}"
        source = result / f"{stem}-corresponding-source.tar.gz"
        shutil.copyfile(args.corresponding_source, source)
        if packaging.digest(source) != reviewed["correspondingSourceSHA256"]:
            raise ReleaseError("Staged Corresponding Source changed after preflight.")

        app_entitlements = work / "ScribWave.entitlements"
        app_entitlements.write_bytes(plistlib.dumps(APP_ENTITLEMENTS))
        for relative, identifier in TARGETS:
            entitlements = ("--entitlements", str(app_entitlements)) if relative == Path(".") else ()
            run("Developer ID signing", "/usr/bin/codesign", "--force", "--sign", identity, "--options", "runtime",
                "--timestamp", "--identifier", identifier, *entitlements, str(app / relative))
        verify_signature(app, name, team)
        upload = work / "notarization.zip"
        zip_app = ("/usr/bin/ditto", "-c", "-k", "--keepParent")
        run("Notarization archive", *zip_app, str(app), str(upload))
        upload_digest = packaging.digest(upload)
        submission = run("Notarization submission", "/usr/bin/xcrun", "notarytool", "submit", str(upload),
                         "--keychain-profile", profile, "--wait", "--output-format", "json", timeout=1800)
        receipt = json.loads(submission.stdout)
        if not isinstance(receipt, dict) or receipt.get("status") != "Accepted":
            raise ReleaseError("Apple did not return an accepted notarization result.")
        run("Staple application ticket", "/usr/bin/xcrun", "stapler", "staple", str(app))

        archive = result / f"{stem}-arm64.zip"
        run("Distribution archive", *zip_app, str(app), str(archive))
        unpacked = work / "verification"
        run("Archive extraction", "/usr/bin/ditto", "-x", "-k", str(archive), str(unpacked))
        verified_app = unpacked / "ScribWave.app"
        verify_signature(verified_app, name, team)
        run("Stapled ticket verification", "/usr/bin/xcrun", "stapler", "validate", str(verified_app))
        run("Gatekeeper assessment", "/usr/sbin/spctl", "--assess", "--type", "execute", str(verified_app))
        after = packaging.audit_bundle(manifest, verified_app, "arm64", signed=True)
        check_signed_payload(before, after, manifest["frameworkBinaries"])

        write_json(result / "before-signing.json", before)
        write_json(result / "after-notarization.json", after)
        write_json(result / "qualification.json", reviewed)
        write_json(result / "notarization.json", {"status": "Accepted", "submittedArchiveSHA256": upload_digest})
        (result / "SHA256SUMS").write_text("".join(
            f"{packaging.digest(item)}  {item.name}\n" for item in sorted(result.iterdir())
        ))
        output.mkdir(mode=0o700)
        try:
            result.rename(output)
        except OSError:
            output.rmdir()
            raise


def main():
    parser = argparse.ArgumentParser(description="Preflight a qualified ScribWave app or prepare its private signed ZIP.")
    modes = parser.add_mutually_exclusive_group(required=True)
    modes.add_argument("--preflight", action="store_true")
    modes.add_argument("--sign-and-notarize", action="store_true")
    parser.add_argument("--app", type=Path, required=True)
    parser.add_argument("--signed-channel", type=Path, help="signed initial appcast for the exact beta channel")
    parser.add_argument("--packaging-report", type=Path, required=True)
    parser.add_argument("--qualification", type=Path, required=True)
    parser.add_argument("--corresponding-source", type=Path, required=True)
    parser.add_argument("--output-dir", type=Path, help="new private directory; required for signing")
    args = parser.parse_args()
    if args.sign_and_notarize != (args.output_dir is not None):
        parser.error("--output-dir is required for signing and forbidden for preflight.")
    try:
        name, team, profile = signing_config()
        version, build = check_bundle(args.app, args.signed_channel, require_updates=args.sign_and_notarize)
        if read_plist(ROOT / "Resources/ScribWave.entitlements") != APP_ENTITLEMENTS:
            raise ReleaseError("App entitlements differ from the approved list.")
        manifest = json.loads(packaging.MANIFEST.read_text())
        packaging.check_inputs(manifest, ROOT / "Package.resolved")
        before = packaging.audit_bundle(manifest, args.app, "arm64")
        reviewed = check_approval(args, before)
        if args.preflight:
            print("Preflight passed. Signing identity and notary profile have not been contacted.")
        else:
            sign_and_notarize(args, manifest, before, reviewed, version, build, name, team, profile)
            print("Private signed and notarized release staged.")
        return 0
    except (ReleaseError, release_updates.UpdateError) as error:
        print(error, file=sys.stderr)
    except (OSError, ValueError, KeyError, TypeError, subprocess.CalledProcessError, plistlib.InvalidFileException):
        print("Release inputs or package inventory failed validation. No release output was finalized.", file=sys.stderr)
    return 1


if __name__ == "__main__":
    sys.exit(main())
