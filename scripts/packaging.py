# SPDX-License-Identifier: GPL-3.0-only
"""Check the pinned inputs and inspect a local ScribWave package without launching it."""

import argparse
import hashlib
import json
import plistlib
import re
import shutil
import subprocess
import sys
from pathlib import Path

from macho_privacy import MAIN_EXECUTABLE, check_private_paths, sanitize_release

ROOT = Path(__file__).resolve().parents[1]
MANIFEST = ROOT / "Resources/Packaging.json"
SYSTEM_LIBRARIES = ("/System/Library/", "/usr/lib/")
MACH_MAGICS = {
    b"\xfe\xed\xfa\xce", b"\xce\xfa\xed\xfe", b"\xfe\xed\xfa\xcf", b"\xcf\xfa\xed\xfe",
    b"\xca\xfe\xba\xbe", b"\xbe\xba\xfe\xca", b"\xca\xfe\xba\xbf", b"\xbf\xba\xfe\xca",
}
MODEL_SUFFIXES = {".gguf", ".mlmodel", ".mlmodelc", ".mlpackage", ".onnx", ".safetensors", ".tflite"}
BUILD_RECEIPT = "BuildProvenance.json"


def digest(path):
    with path.open("rb") as stream:
        hasher = hashlib.sha256()
        for chunk in iter(lambda: stream.read(1024 * 1024), b""):
            hasher.update(chunk)
        return hasher.hexdigest()


def write_build_receipt(app, revision, configuration, architecture):
    if not re.fullmatch(r"[a-f0-9]{40}", revision):
        raise ValueError("A full Git commit is required for build provenance")
    destination = app / "Contents/Resources" / BUILD_RECEIPT
    if destination.exists() or destination.is_symlink():
        raise FileExistsError("Build provenance already exists")
    receipt = {"sourceCommit": revision, "configuration": configuration, "architecture": architecture}
    if configuration == "release":
        receipt["releaseSanitization"] = sanitize_release(app)
    receipt["executableSHA256"] = digest(app / MAIN_EXECUTABLE)
    with destination.open("x") as stream:
        json.dump(receipt, stream, indent=2, sort_keys=True)
        stream.write("\n")


def check_release_sanitization(app, provenance):
    proof = provenance["releaseSanitization"]
    hashes = {"originalExecutableSHA256", "strippedExecutableSHA256", "unchangedMappedBytesSHA256"}
    if (not isinstance(proof, dict)
            or set(proof) != hashes | {"method", "removedDebugSymbols", "knownPublicPathOccurrences"}
            or proof["method"] != "apple-strip-S"
            or any(not re.fullmatch(r"[a-f0-9]{64}", str(proof[key])) for key in hashes)
            or proof["strippedExecutableSHA256"] != provenance["executableSHA256"]
            or type(proof["removedDebugSymbols"]) is not int or proof["removedDebugSymbols"] < 0
            or type(proof["knownPublicPathOccurrences"]) is not int
            or proof["knownPublicPathOccurrences"] != check_private_paths(app)):
        raise ValueError("Release path sanitization does not match the staged bundle")


def require_digest(path, expected):
    if path.is_symlink() or not path.is_file() or digest(path) != expected:
        raise ValueError(f"missing or changed pinned file: {path}")


def check_inputs(manifest, resolved, cache=None):
    pins = json.loads(resolved.read_text())["pins"]
    actual = {pin["identity"]: {"location": pin["location"], **pin["state"]} for pin in pins}
    if (manifest["schema"] != 1 or actual != manifest["pins"] or len(actual) != len(pins)
            or any(pin["kind"] != "remoteSourceControl" for pin in pins)):
        raise ValueError("Package.resolved differs from the reviewed packaging manifest")
    if cache is not None:
        for archive in manifest["archives"].values():
            filename = re.sub(r"[^a-zA-Z0-9]", "_", archive["url"])
            require_digest(cache / filename, archive["sha256"])


def copy_notices(manifest, scratch, resources):
    checkouts = scratch / "checkouts"
    for checkout in sorted(checkouts.iterdir()):
        identity = checkout.name.lower()
        git = ["/usr/bin/git", "--no-optional-locks", "-C", str(checkout)]
        revision = subprocess.check_output([*git, "rev-parse", "HEAD"], text=True).strip()
        dirty = subprocess.check_output([*git, "status", "--porcelain", "--untracked-files=all"], text=True)
        if revision != manifest["pins"].get(identity, {}).get("revision") or dirty:
            raise ValueError(f"unreviewed or modified SwiftPM checkout: {checkout.name}")
    if {path.name.lower() for path in checkouts.iterdir()} != set(manifest["pins"]):
        raise ValueError("SwiftPM checkout inventory differs from the reviewed manifest")

    # SwiftPM checks the archive, and this confirms the selected static macOS library.
    nemo = manifest["archives"]["NeMo"]
    require_digest(scratch / "artifacts" / nemo["staticLibrary"], nemo["staticLibrarySHA256"])
    licenses = resources / "Licenses"
    licenses.mkdir()
    for notice in manifest["checkoutNotices"]:
        source = checkouts / notice["checkout"] / notice["path"]
        require_digest(source, notice["sha256"])
        shutil.copyfile(source, licenses / notice["destination"])
    for name, notice in manifest["repositoryNotices"].items():
        source = ROOT / notice["path"]
        require_digest(source, notice["sha256"])
        destination = licenses / name
        destination.parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(source, destination)
    for source in (ROOT / "COPYRIGHT.md", ROOT / "NOTICE", MANIFEST):
        shutil.copyfile(source, licenses / source.name)
    shutil.copytree(ROOT / "LICENSES/third-party", licenses / "AdaptedSource")


def check_names(folder, expected, allow_localizations=False):
    actual = {p.name for p in folder.iterdir()
              if not (allow_localizations and p.is_dir() and p.name.endswith(".lproj"))}
    if actual != expected:
        raise ValueError(f"{folder.name} differs from the allowlist. Missing: {sorted(expected - actual)}. "
                         f"Unexpected: {sorted(actual - expected)}")


def inspect_mach(path, architecture, main, allowed_links):
    archs = subprocess.check_output(["/usr/bin/xcrun", "lipo", "-archs", str(path)],
                                    text=True, stderr=subprocess.PIPE).split()
    if architecture not in archs or (main and archs != [architecture]):
        raise ValueError(f"wrong binary architecture: {path.name} ({', '.join(archs)})")
    output = subprocess.check_output(["/usr/bin/xcrun", "otool", "-arch", architecture, "-L", str(path)],
                                     text=True, stderr=subprocess.PIPE)
    links = [line.strip().split(" (", 1)[0] for line in output.splitlines()[1:] if line.startswith("\t")]
    for link in links:
        if (link not in allowed_links and not link.startswith(SYSTEM_LIBRARIES)
                and not re.fullmatch(r"@rpath/libswift[A-Za-z0-9_]+\.dylib", link)):
            raise ValueError(f"unexpected dynamic dependency in {path.name}: {link}")
    return {"architectures": archs, "links": links}


def audit_bundle(manifest, app, architecture, *, signed=False):
    """Inventory a bundle. Signed input also requires external signature and payload checks."""
    contents = app / "Contents"
    resources = contents / "Resources"
    frameworks = contents / "Frameworks"
    main_path = MAIN_EXECUTABLE
    framework_paths = {f"Contents/Frameworks/{path}": value for path, value in manifest["frameworkBinaries"].items()}
    expected_code = {main_path, *framework_paths}
    allowed_links = {
        "@rpath/Sparkle.framework/Versions/B/Sparkle",
        "@rpath/llama.framework/Versions/Current/llama",
        "@rpath/llama.framework/Versions/A/llama",
    }

    if app.is_symlink() or contents.is_symlink() or (contents / "Info.plist").is_symlink():
        raise ValueError("the app, Contents and Info.plist must be in the staged bundle")
    content_names = {"Frameworks", "Info.plist", "MacOS", "Resources"}
    if signed:
        content_names.add("_CodeSignature")
        if (contents / "CodeResources").is_file():
            content_names.add("CodeResources")
    check_names(contents, content_names)
    check_names(contents / "MacOS", {"ScribWave"})
    check_names(frameworks, {"Sparkle.framework", "llama.framework"})
    resource_names = {"AppIcon.icns", "Licenses", *manifest["resourceBundles"]}
    build_receipt = resources / BUILD_RECEIPT
    if build_receipt.exists() or build_receipt.is_symlink():
        resource_names.add(BUILD_RECEIPT)
    check_names(resources, resource_names, allow_localizations=True)
    metadata = plistlib.loads((contents / "Info.plist").read_bytes())
    if (metadata.get("CFBundleIdentifier") != "fr.blancconseil.scribwave"
            or metadata.get("CFBundleExecutable") != "ScribWave"):
        raise ValueError("unexpected application identity")

    app_root = app.resolve(strict=True)
    installed = {}
    for path in sorted(contents.rglob("*")):
        relative = path.relative_to(app).as_posix()
        if (path.suffix.lower() in MODEL_SUFFIXES or path.name in {"XPCServices", ".DS_Store"}
                or path.name.startswith("._")):
            raise ValueError(f"excluded payload: {relative}")
        if path.is_symlink():
            target = path.readlink()
            if target.is_absolute() or not path.resolve(strict=True).is_relative_to(app_root):
                raise ValueError(f"external bundle symlink: {relative}")
            installed[relative] = {"symlink": str(target)}
        elif path.is_file():
            with path.open("rb") as stream:
                magic = stream.read(4)
            entry = {"sha256": digest(path)}
            if magic in MACH_MAGICS:
                if relative not in expected_code:
                    raise ValueError(f"unexpected Mach-O binary: {relative}")
                entry.update(inspect_mach(path, architecture, relative == main_path, allowed_links))
            installed[relative] = entry

    for path in expected_code:
        if "architectures" not in installed.get(path, {}):
            raise ValueError(f"missing Mach-O binary: {path}")
    for path, expected in framework_paths.items():
        if not signed and installed[path]["sha256"] != expected:
            raise ValueError(f"changed framework binary: {path}")

    licenses = resources / "Licenses"
    for notice in manifest["checkoutNotices"]:
        require_digest(licenses / notice["destination"], notice["sha256"])
    for name, notice in manifest["repositoryNotices"].items():
        require_digest(licenses / name, notice["sha256"])
    for source in (ROOT / "NOTICE", ROOT / "COPYRIGHT.md", MANIFEST):
        require_digest(licenses / source.name, digest(source))
    for source in (ROOT / "LICENSES/third-party").rglob("*"):
        if source.is_file():
            require_digest(licenses / "AdaptedSource" / source.relative_to(ROOT / "LICENSES/third-party"), digest(source))
    report = {"architecture": architecture, "files": installed}
    if BUILD_RECEIPT in resource_names:
        if build_receipt.is_symlink() or not build_receipt.is_file():
            raise ValueError("Invalid build provenance file")
        provenance = json.loads(build_receipt.read_text())
        required = {"sourceCommit", "configuration", "architecture", "executableSHA256"}
        if isinstance(provenance, dict) and provenance.get("configuration") == "release":
            required.add("releaseSanitization")
        if (not isinstance(provenance, dict)
                or set(provenance) != required
                or not re.fullmatch(r"[a-f0-9]{40}", str(provenance["sourceCommit"]))
                or provenance["configuration"] not in ("debug", "release")
                or provenance["architecture"] != architecture
                or not re.fullmatch(r"[a-f0-9]{64}", str(provenance["executableSHA256"]))
                or (not signed and provenance["executableSHA256"] != installed[main_path]["sha256"])):
            raise ValueError("Build provenance does not match the staged executable")
        if provenance["configuration"] == "release":
            check_release_sanitization(app, provenance)
        report["buildProvenance"] = provenance
    return report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    modes = parser.add_subparsers(dest="mode", required=True)
    inputs = modes.add_parser("inputs", help="check the lock and optionally preflight a local archive cache")
    inputs.add_argument("--cache", type=Path)
    notices = modes.add_parser("notices", help="stage verified notices from pinned build inputs")
    notices.add_argument("scratch", type=Path)
    notices.add_argument("resources", type=Path)
    receipt = modes.add_parser("build-receipt", help="sanitize release paths and record the executable and source commit")
    receipt.add_argument("app", type=Path)
    receipt.add_argument("revision")
    receipt.add_argument("configuration", choices=["debug", "release"])
    receipt.add_argument("architecture", choices=["arm64", "x86_64"])
    verify = modes.add_parser("verify", help="read and verify a staged application bundle")
    verify.add_argument("app", type=Path)
    verify.add_argument("--arch", choices=["arm64", "x86_64"], default="arm64")
    verify.add_argument("--report", type=Path)
    args = parser.parse_args()
    try:
        manifest = json.loads(MANIFEST.read_text())
        check_inputs(manifest, ROOT / "Package.resolved", args.cache if args.mode == "inputs" else None)
        if args.mode == "notices":
            copy_notices(manifest, args.scratch, args.resources)
        elif args.mode == "build-receipt":
            write_build_receipt(args.app, args.revision, args.configuration, args.architecture)
        elif args.mode == "verify":
            report = audit_bundle(manifest, args.app, args.arch)
            if args.report:
                if args.report.resolve().is_relative_to(args.app.resolve()):
                    raise ValueError("write the report beside the app")
                args.report.write_text(json.dumps(report, indent=2, sort_keys=True) + "\n")
        print(f"ScribWave packaging {args.mode} checks passed.", file=sys.stderr)
        return 0
    except (ValueError, OSError, KeyError, RuntimeError, plistlib.InvalidFileException, subprocess.CalledProcessError) as exc:
        print(f"packaging: {exc}", file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main())
