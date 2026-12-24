# arm64 preview qualification

[Français](PREVIEW-QUALIFICATION.fr.md)

The package report and digests identify debug build `72c475f`. Its
ScribWave source archive is from the same commit. All 18 targeted Swift
tests passed at `217a017`, including migration through the model called by
the interface. Run the complete suite and desktop check in a test session.
Some cases register global keyboard shortcuts.

## One desktop scenario

Use an existing test session, an available local model and a blank
TextEdit document. Verify the SHA-256 for the debug zip and
`fixture/workspace.json`. Record the macOS version and app identity
`fr.blancconseil.scribwave`, version `0.0.0` (build `1`).

1. Open Settings → ScribWave and preview `fixture/workspace.json`. Cancel,
   reopen and import history and vocabulary. Check “Le carnet de test est
   prêt.” and “scrive ouève” → “ScribWave”. Verify zero additions in a
   second preview, restore before changing the workspace, and compare the
   source SHA-256.
2. In Settings → Permissions, record the microphone and Accessibility
   states. Select AirPods and start dictation. After microphone denial,
   check that capture stops and opening System Settings takes an explicit
   click. Allow microphone access in the test session. If Accessibility is
   missing, verify the app offers the permission action. Grant it for paste.
3. Copy `SENTINEL-01`, enable automatic paste and turn off the persistent
   clipboard copy. Dictate “The blue notebook is on the table” into TextEdit.
   Expect one insertion and restoration of the clipboard sentinel. For the
   interruption check, start a few words and disconnect the AirPods input.
   If the capture reports a loss after recording speech, verify it offers a
   retry. Record an automatic switch to another live microphone as a
   fallback and leave the interruption case open.

## Evidence for distribution

| Component | Verified | Open |
| --- | --- | --- |
| ScribWave | Git source archive from the app’s build commit, package report and SHA-256. Five SwiftPM source trees were archived at their locked revisions. | Pair the final binary with its complete Corresponding Source and manifest. |
| NeMo | The official v0.3.4 job reports Rust 1.100.0 and the archive SHA-256. All 18 compressed FSTs from `2e08564` match byte-for-byte in the arm64 library and debug executable. The Rust port and NVIDIA source archives, `rust-src`, all 68 NeMo `Cargo.lock` registry archives and the notices for 37 candidate crates are verified. | Lock the eight-language grammar export, capture the exact final link and rebuild with `--locked`. |
| llama.cpp | The b10549 archive has a verified GitHub attestation for `b2e5e9b`. Its workflow runs `./build-xcframework.sh macos ios-device` with Xcode 26.4. | Mirror the exact llama.cpp source tree, Metal and linked inputs. Verify a framework rebuild or document the precise inputs and outputs of the attested build. |
| Sparkle | Archive SHA-256, release run at `19041aaa` and package-management update `eef1a53`. The locked source and framework agree on 2.10.0 (2064). | Preserve the Distribution recipe and version change. Detailed logs have expired. Verify the rebuilt payload and XPC exclusions. |

[NeMo run](https://github.com/FluidInference/text-processing-rs/actions/runs/43474049361) ·
[llama.cpp workflow](https://github.com/ggml-org/llama.cpp/blob/b2e5e9b28b2484fbf94b543432ece638996a8b97/.github/workflows/release.yml) ·
[Sparkle run](https://github.com/sparkle-project/Sparkle/actions/runs/34788161502)

1. Pin the grammar export inputs, Python, Pynini and OpenFST versions,
   whitelists, encoding and ordering. The NVIDIA exporter writes FAR
   archives. Zlib level 6 reproduces all 18 DEFLATE streams from the existing
   raw FSTs. Preserve the original gzip metadata when comparing compressed
   files. Document and test generation of the raw FSTs against the recorded
   digests and normalization tests.
   Build with Rust 1.100.0 for `aarch64-apple-darwin`, using `--locked` and
   `--features ffi,fst-engine`. Preserve the build dependencies and link map.
2. Archive the attested llama.cpp source. Record the Sparkle build settings
   and validate Sparkle, Autoupdate and Updater. Update the package
   manifest and rerun the gates if a binary dependency is replaced.
3. Assemble the final Corresponding Source with all build and installation
   scripts, notices, tool versions and patches. Verify the package and
   instructions from a clean environment. Qualify the signed installer
   separately and record the checksums of the binary and its sources.
   Treat bit-for-bit reproducibility as a separate audit measure.

A source preview can carry the ScribWave repository or its source archive
after review, with GPL-3.0-only, the historical Apache grant and third-party
notices. The debug zip and partial source kit are private qualification
material. [Licensing and provenance](BINARY-PACKAGING.md).
