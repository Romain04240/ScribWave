# SPDX-License-Identifier: GPL-3.0-only
"""Exercise the packaging checks with a small synthetic app and no build dependencies."""

import json
import plistlib
import shutil
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "scripts"))
import packaging


class PackagingCheck(unittest.TestCase):
    def setUp(self):
        temporary = tempfile.TemporaryDirectory()
        self.addCleanup(temporary.cleanup)
        self.temp = Path(temporary.name)
        self.app = self.temp / "ScribWave.app"
        self.contents = self.app / "Contents"
        self.resources = self.contents / "Resources"
        self.licenses = self.resources / "Licenses"
        self.manifest = json.loads(packaging.MANIFEST.read_text())
        self.manifest["checkoutNotices"] = []
        self.write("Contents/Info.plist", plistlib.dumps({
            "CFBundleIdentifier": "fr.blancconseil.scribwave", "CFBundleExecutable": "ScribWave",
        }))
        self.write("Contents/Resources/AppIcon.icns", b"synthetic icon")
        for name in self.manifest["resourceBundles"]:
            (self.resources / name).mkdir()
        self.mach_header = b"\xcf\xfa\xed\xfe"
        self.write("Contents/MacOS/ScribWave", self.mach_header)
        for name in self.manifest["frameworkBinaries"]:
            fake = self.write(f"Contents/Frameworks/{name}", self.mach_header + name.encode())
            self.manifest["frameworkBinaries"][name] = packaging.digest(fake)
        for name, reference in self.manifest["repositoryNotices"].items():
            self.write(f"Contents/Resources/Licenses/{name}", (ROOT / reference["path"]).read_bytes())
        for source in (ROOT / "NOTICE", ROOT / "COPYRIGHT.md", packaging.MANIFEST):
            shutil.copyfile(source, self.licenses / source.name)
        shutil.copytree(ROOT / "LICENSES/third-party", self.licenses / "AdaptedSource")
        inspect = patch.object(packaging, "inspect_mach", return_value={"architectures": ["arm64"], "links": []})
        self.addCleanup(inspect.stop)
        self.inspect = inspect.start()

    def write(self, relative, data):
        path = self.app / relative
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)
        return path

    def audit(self):
        return packaging.audit_bundle(self.manifest, self.app, "arm64")

    def test_audited_payload_and_internal_framework_link(self):
        framework = self.contents / "Frameworks/llama.framework"
        (framework / "llama").symlink_to("Versions/A/llama")
        result = self.audit()
        self.assertEqual(result["architecture"], "arm64")
        self.assertEqual(result["files"]["Contents/Frameworks/llama.framework/llama"]["symlink"], "Versions/A/llama")
        self.assertEqual(self.inspect.call_count, 5)

    def test_changed_lock(self):
        resolved = ROOT / "Package.resolved"
        packaging.check_inputs(self.manifest, resolved)
        lock = json.loads(resolved.read_text())
        lock["pins"][0]["state"]["revision"] = "0" * 40
        changed = self.temp / "changed.resolved"
        changed.write_text(json.dumps(lock))
        with self.assertRaisesRegex(ValueError, "reviewed packaging manifest"):
            packaging.check_inputs(self.manifest, changed)

    def test_missing_notice(self):
        (self.licenses / "NeMo/NOTICE").unlink()
        with self.assertRaisesRegex(ValueError, "NeMo/NOTICE"):
            self.audit()

    def test_changed_framework(self):
        code = "Contents/Frameworks/llama.framework/Versions/A/llama"
        self.write(code, self.mach_header + b"changed")
        with self.assertRaisesRegex(ValueError, "changed framework binary"):
            self.audit()

    def test_build_receipt_records_exact_executable_and_cannot_be_reissued_in_place(self):
        packaging.write_build_receipt(self.app, "a" * 40, "debug", "arm64")
        report = self.audit()
        self.assertEqual(report["buildProvenance"]["sourceCommit"], "a" * 40)
        self.assertEqual(report["buildProvenance"]["executableSHA256"],
                         report["files"][packaging.MAIN_EXECUTABLE]["sha256"])
        with self.assertRaises(FileExistsError):
            packaging.write_build_receipt(self.app, "b" * 40, "debug", "arm64")
        self.write(packaging.MAIN_EXECUTABLE, self.mach_header + b"changed executable")
        with self.assertRaisesRegex(ValueError, "Build provenance does not match"):
            self.audit()

    def test_release_receipt_requires_path_sanitization(self):
        packaging.write_build_receipt(self.app, "a" * 40, "debug", "arm64")
        path = self.resources / packaging.BUILD_RECEIPT
        receipt = json.loads(path.read_text())
        receipt["configuration"] = "release"
        path.write_text(json.dumps(receipt))
        with self.assertRaisesRegex(ValueError, "Build provenance does not match"):
            self.audit()

    def test_release_path_scan_allows_only_reviewed_dependency_locations(self):
        framework = "Contents/Frameworks/llama.framework/Versions/A/llama"
        public_path = b"/Users/runner/work/llama.cpp/llama.cpp/ggml/ggml.c"
        self.write(framework, public_path)
        self.assertEqual(packaging.check_private_paths(self.app), 1)
        self.write("Contents/Resources/resource", public_path)
        with self.assertRaisesRegex(ValueError, "local developer path"):
            packaging.check_private_paths(self.app)
        self.write("Contents/Resources/resource", b"/private/var/folders/fake/build/example.swift")
        with self.assertRaisesRegex(ValueError, "local developer path"):
            packaging.check_private_paths(self.app)

    def test_unreviewed_luxtts_bundle(self):
        (self.resources / "FluidAudio_LuxTtsG2pResources.bundle").mkdir()
        with self.assertRaisesRegex(ValueError, "LuxTtsG2pResources"):
            self.audit()

    def test_model_payload(self):
        name = self.manifest["resourceBundles"][0]
        (self.resources / name / "synthetic.mlmodelc").mkdir()
        with self.assertRaisesRegex(ValueError, "excluded payload"):
            self.audit()

    def test_unexpected_native_code(self):
        name = self.manifest["resourceBundles"][0]
        self.write(f"Contents/Resources/{name}/synthetic", self.mach_header)
        with self.assertRaisesRegex(ValueError, "unexpected Mach-O binary"):
            self.audit()

    def test_external_symlink(self):
        outside = self.temp / "outside"
        outside.touch()
        framework = self.contents / "Frameworks/llama.framework"
        (framework / "llama").symlink_to(outside)
        with self.assertRaisesRegex(ValueError, "external bundle symlink"):
            self.audit()


if __name__ == "__main__":
    unittest.main()
