# Binary qualification and Corresponding Source

[Français](BINARY-PACKAGING.fr.md)

The first qualification target is a local macOS application with an arm64
main executable. The upstream llama and Sparkle frameworks and the Sparkle
helpers still carry their original arm64 and x86_64 slices. The
[private signing phase](FIRST-RELEASE.fr.md#point-dentrée-privé) requires a
qualified candidate. The update-test command remains inactive.

## Reviewed build and payload

The [packaging manifest](../../Resources/Packaging.json) records the five
SwiftPM pins, three archive SHA-256 digests, selected NeMo static library
hash, exact framework executable hashes and notice inputs. The three archive
digests matched the locked manifests, the GitHub release metadata and the
local cache. Native inspection of Sparkle and llama showed the declared
framework paths and macOS system libraries. NeMo is a static input.

The build script uses only resolved versions and stages a fresh app. It
installs the complete Argmax and Sparkle notices, the original and current
ScribWave notices, the FluidAudio, FastCluster, VBx and llama texts, and the
verified NeMo and Rust notices. Only the ScribWave application and Core
SwiftPM resource bundles are accepted. Additional native code, the excluded
model formats, Sparkle XPC services, external symlinks, altered framework
executables and missing notices stop packaging. The final report lists the
files and symlinks, digests, slices and dynamic libraries in the staged app.

The application uses FluidAudio for Parakeet, Cohere and live transcription.
The pinned upstream manifest makes the LuxTTS resource target conditional
on the TTS trait. The pinned Parakeet, Cohere, VAD and diarization sources
have no synthesis imports or calls. ScribWave explicitly selects
`Diarizer` and `NemoTextProcessing` and leaves synthesis out of the build.
The capture and diarization paths and NeMo normalization are retained.
SwiftPM produced only the two expected ScribWave resource bundles in the
qualification scratch directory. The compiled FluidAudio object retained
diarization symbols and its NeMo C imports. Inspection found none of the
LuxTTS, Kokoro, PocketTTS or Chatterbox manager symbols. The arm64 debug
app at commit `72c475f` passed the package, notice and EN/FR resource checks.
[Pinned FluidAudio manifest](https://github.com/FluidInference/FluidAudio/blob/a4a2679591e9c9c2fa73c417f60c5cdc1930bdfb/Package%40swift-6.2.swift).

## Source manifest to deliver with the exact binary

| Part | Material to make available for the exact distributed build |
| --- | --- |
| ScribWave and adapted code | The maintained source at the exact shipping commit, with the license and provenance files, `Resources`, `Package.swift`, `Package.resolved`, the packaging manifest and scripts to build, place, and install the application. Use the source archive exclusions in `.gitattributes` for the historical website, archived artwork and developer-only materials. Record the Swift, macOS SDK, Xcode, deployment target, architecture and build flags. Record any patches used. |
| Swift packages | Source trees at each of the five locked commits, retaining notices and any generator or resources used for the shipped targets. This covers Argmax WhisperKit, SpeakerKit and tokenizer code, FluidAudio including FastCluster and VBx, the Swift llama wrapper and Sparkle. Swift Argument Parser is in the lock for an unshipped CLI path. Keep it as a resolved build input. |
| NeMo · `2e08564` | `text-processing-rs` v0.3.4 source, headers and module maps, the exact Cargo source dependency graph, licenses, the Rust toolchain provenance, and build and installation scripts. Include NVIDIA grammar source at `1f12635`, its preferred editable form and the tool versions, inputs and commands that produce the weighted FSTs admitted to the library. [NeMo build workflow](https://github.com/FluidInference/text-processing-rs/blob/2e0856474b82fd0a8b6f8d1820639b999331c7fe/.github/workflows/xcframework.yml) · [Grammar source](https://github.com/NVIDIA/NeMo-text-processing/tree/1f1263579fe57ba7ed783cad3dddee710fcc5064). |
| Rust · `0ef1bc3` | The two architecture slices of the static NeMo library list the same named Rust archive members. Rust 1.100.0 source revision `0ef1bc3` appears in its compiled paths. The [Rust inventory](../../LICENSES/NeMo/Rust-SOURCES.json) records 37 registry crates selected conservatively from both exact lockfiles, their archive digests and full notice hashes. It includes multiple locked versions where the archives and lockfiles do not identify a unique version. The notice bundle also carries Rust's main notices and the compiler-builtins LLVM exception. Confirm the actual final linker map and runtime copyright inventory before release. |
| llama.cpp · `b2e5e9b` | Include the source at b10549, CMake and the Apple XCFramework build script, ggml and Metal sources and the linked libraries' notices. The pinned script enables the embedded Metal library and MTMD and disables the server, tools, examples, tests and OpenMP. Check the exact release build configuration and any statically linked components before claiming source correspondence. [Pinned build recipe](https://github.com/ggml-org/llama.cpp/blob/b2e5e9b28b2484fbf94b543432ece638996a8b97/build-xcframework.sh). |
| Sparkle · `eef1a53` | The full vendored libraries and complete SwiftPM archive license, source for Sparkle, Autoupdate and Updater, Xcode project and `make release` workflow. Record the packaging exclusions and pre-sign and post-sign inventories when that separate phase is approved. [Pinned release recipe](https://github.com/sparkle-project/Sparkle/blob/eef1a539a373c1f1a320624b1130fc5de7b2e100/.github/workflows/create-draft-release.yml). |

The revision list is preparation for Corresponding Source. For distribution,
publish a complete source archive or provide compliant access beside the
binary from the same place. Include source and build instructions sufficient
to rebuild the shipped configuration from an empty workspace. Record the
archive SHA-256 with the application and retain the paired files.
[GPLv3 sections 1 and 6](https://www.gnu.org/licenses/gpl-3.0.html).

## Remaining evidence

The private qualification kit pairs the debug app with the ScribWave source
archive at `72c475f`, five SwiftPM snapshots, and verified Rust port, NVIDIA,
Rust library and registry source archives. All 18 compressed grammars from
the Rust port match bytes in the arm64 app. The
[preview qualification checklist](PREVIEW-QUALIFICATION.md) records these
inputs, upstream build provenance and remaining work. The [source recipes](CORRESPONDING-SOURCE.md)
record the archived llama.cpp build tree and the verified Sparkle patch.

- Reproduce or replace the NeMo release library through a source build with
  fixed tools and `cargo --locked`. The vendor's release recipe uses a
  moving Rust stable toolchain and omits `--locked`. Verify the FST generator
  and inputs and map the final link against the archive. The static archive
  inspection covers all selected notices conservatively.
- Verify a build from the archived llama.cpp tree and confirm the linked inputs.
  Validate a rebuild of Sparkle and its retained helpers using the pinned
  source and recorded version inputs. Preserve the packaging exclusions.
- Qualify the desktop paths in a test session. The arm64 debug package has
  bundle ID `fr.blancconseil.scribwave`, version `0.0.0` (build `1`).
  The targeted Swift run passed all 18 tests across migration (nine),
  permissions (four), audio input (three) and clipboard (two, with four
  combinations in one test).
  The complete suite includes cases that register global keyboard shortcuts.
  Run it in a test session along with the [desktop check](INTEGRATION-CHECK.md).
- Validate the signed installer and host the paired source only in the
  separate distribution phase. Keep model weights, download caches and
  historical web assets outside the installer. See the
  [model attribution table](LICENSE-AUDIT.md#models-and-other-downloads).

```sh
python3 scripts/packaging.py inputs --cache "$HOME/Library/Caches/org.swift.swiftpm/artifacts"
python3 Tests/packaging_check.py -v
scribwave_scratch="$(mktemp -d "${TMPDIR:-/tmp}/scribwave-arm64.XXXXXX")"
SCRIBWAVE_BUILD_DIR="$scribwave_scratch" bash scripts/build-app.sh debug arm64
swift test --force-resolved-versions -j 2 --scratch-path "$scribwave_scratch" --arch arm64 --no-parallel \
  --filter 'WorkspaceMigrationTests|PermissionRequestsTests|dictation(RetriesSilentStartup|RequiresConsecutiveZeros|FinalizationSees|MarksOnlyTemporary|ManualPasteClears)'
```

The packager writes `ScribWave.package-contents.json` beside the app. The
procedure fixes dependency revisions and inventories the output. Byte-for-byte
reproducibility of the complete binary remains to be demonstrated.

Eight static packaging cases passed. The native verifier also accepted a
scratch bundle containing the actual pinned frameworks and notices and a
minimal arm64 test executable. The successful debug build used Xcode 27.3
(27C47), macOS SDK 27.3 and Swift 6.4.4 with no model downloads.
