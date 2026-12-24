# License audit for the GPLv3 transition

Reviewed 24 December 2026 against `Package.resolved` and the pinned package
manifests, including the Swift 6.2 manifest selected for FluidAudio. The source
licenses below were inspected at their pinned revisions. Binary release
metadata was checked against the manifest checksums. This review did not build an app, inspect the contents of the three binary archives, re-create the binaries or qualify Corresponding Source. The [native source cutover](../../COPYRIGHT.md) has a separate scope. This remains an open binary distribution audit.

## Source publication boundary

The tree used for the native source cutover has no tracked compiled frameworks,
executables, model weights or audio in the maintained application paths.
`Package.swift` and `Package.resolved` point to separate dependencies at the
same revisions as the prior preview. The two unchanged developer resource
trees, inherited website and archived artwork remain in Git. The local
`git archive` export excludes these paths. The project’s home page uses
separately created ScribWave banner artwork.

The inherited code was originally published under Apache-2.0. The audit
identified VoiceInk adaptations already covered by GPLv3 in the compiled
source, along with MIT and BSD adaptations. Their exact source references
and retained notices are in the [third-party source inventory](../../LICENSES/third-party/README.md).
The BetterShot revision’s AGPL notice refers to separate Cap 3D rendering
files. The adaptation described in `docs/oss-reuse.md` uses only the
BSD-covered ToastWindow and GlassSurface files, which were checked at the
cited revision. This review supports the [scope stated in COPYRIGHT.md](../../COPYRIGHT.md)
and makes no license grant for the excluded material.

## Native build dependencies

| Locked component | Evidence and scope |
| --- | --- |
| Argmax OSS Swift 1.1.0 · `1e2a163` | `MIT`. Its tokenizer code carries `Apache-2.0` notices. The app links WhisperKit and SpeakerKit. The server dependencies are conditional on `BUILD_ALL` and absent from this lockfile. Keep the server option off for this distribution. [License](https://github.com/argmaxinc/argmax-oss-swift/blob/1e2a163736dfa5a198e637ae44c114e1c6d5cc2d/LICENSE) · [Notices](https://github.com/argmaxinc/argmax-oss-swift/blob/1e2a163736dfa5a198e637ae44c114e1c6d5cc2d/NOTICES) · [Manifest](https://github.com/argmaxinc/argmax-oss-swift/blob/1e2a163736dfa5a198e637ae44c114e1c6d5cc2d/Package.swift) |
| Swift Argument Parser 1.8.2 · `6a52f32` | `Apache-2.0 WITH Swift-exception`. Resolved for Argmax’s CLI target and recorded in the build inputs. The native app’s targets do not depend on that CLI. Preserve its full text if shipped. [License and exception](https://github.com/apple/swift-argument-parser/blob/6a52f3251125d74daf04fcbd5e6f08a75d074382/LICENSE.txt) |
| FluidAudio 0.18.7 · `a4a2679` | Top-level `Apache-2.0`. The manifest includes FastCluster (`BSD-2-Clause` notice), VBx (`Apache-2.0` notice), and default traits for diarization, TTS and NeMo. The LuxTTS bundle and the NeMo binary have separate obligations, detailed below. [License](https://github.com/FluidInference/FluidAudio/blob/a4a2679591e9c9c2fa73c417f60c5cdc1930bdfb/LICENSE) · [Swift 6.2 manifest](https://github.com/FluidInference/FluidAudio/blob/a4a2679591e9c9c2fa73c417f60c5cdc1930bdfb/Package%40swift-6.2.swift) · [Dependency notices](https://github.com/FluidInference/FluidAudio/tree/a4a2679591e9c9c2fa73c417f60c5cdc1930bdfb/ThirdPartyLicenses) |
| llama.swift 2.10549.0 · `716419d` and llama.cpp `b10549` | Both top-level licenses are `MIT`. The llama.cpp license in the repository matches the upstream tag byte-for-byte. The manifest checksum for the XCFramework matches GitHub’s reported release digest. Inventory linked components of the actual macOS slice and include their notices and corresponding build sources. [Wrapper manifest](https://github.com/mattt/llama.swift/blob/716419d4d7aa542fce301e809cde7234c68ddbc6/Package.swift) · [Wrapper license](https://github.com/mattt/llama.swift/blob/716419d4d7aa542fce301e809cde7234c68ddbc6/LICENSE.md) · [llama.cpp license](https://github.com/ggml-org/llama.cpp/blob/b10549/LICENSE) · [Binary release](https://github.com/ggml-org/llama.cpp/releases/tag/b10549) |
| Sparkle 2.10.0 · `eef1a53` | `MIT` with bundled external notices for bsdiff/bspatch and the signature verifier (two-clause BSD terms), sais-lite (`MIT`) and the Ed25519 C implementation (`Zlib` terms). The manifest checksum matches the SwiftPM archive’s reported release digest. Keep the complete external notices. Updater activation is a separate gate. [Full pinned license](https://github.com/sparkle-project/Sparkle/blob/eef1a539a373c1f1a320624b1130fc5de7b2e100/LICENSE) · [Manifest](https://github.com/sparkle-project/Sparkle/blob/eef1a539a373c1f1a320624b1130fc5de7b2e100/Package.swift) · [Binary release](https://github.com/sparkle-project/Sparkle/releases/tag/2.10.0) |

### FluidAudio obligations identified

**LuxTTS pronunciation data.** FluidAudio’s default TTS trait includes
`LuxTtsG2pResources`, and ScribWave’s current packaging loop copies SwiftPM
resource bundles. The pinned license notice identifies eSpeak NG material
(`GPL-3.0-or-later`), FrequencyWords (`CC-BY-SA-4.0`) and an English word
list (`Unlicense`). The current script copies FluidAudio’s top-level
Apache license and does not install the specific LuxTTS notice. A compatible
GPL version can be selected for material offered under GPL-3.0-or-later, and
Creative Commons recognizes one-way BY-SA 4.0 to GPLv3 compatibility for
qualifying adaptations. The specific data attribution and preferred form
for modification still need to be accounted for. First check whether the
unused TTS feature and its data bundle can be excluded and verify the result
in the actual distributable. If included, ship the applicable notices and
obtain the source inputs, revisions and generation steps. [Pinned LuxTTS notice](https://github.com/FluidInference/FluidAudio/blob/a4a2679591e9c9c2fa73c417f60c5cdc1930bdfb/ThirdPartyLicenses/LuxTtsEnglishG2P-LICENSE.md) · [Creative Commons compatibility](https://creativecommons.org/compatible-licenses/).

**NeMo text processing.** FluidAudio enables NemoTextProcessing by default
on macOS, with a pinned v0.3.4 XCFramework. The build script links Rust with
`ffi,fst-engine` and the manifest checksum matches the release metadata.
The port and NVIDIA grammar sources use `Apache-2.0`. The vendor’s
third-party notice records permissive licenses for static dependencies,
including `rustfst` 1.3.1 and `flate2` 1.1.9. The tag lockfile also
records `lazy_static` 1.5.0, `miniz_oxide` 0.8.9, `nom` 7.1.3,
`bitflags` 2.13.0 and `anyhow` 1.0.103. The build command does not
pass `--locked`. Confirm the actual build inputs, the notices and the
source for the grammar artifacts and Rust dependencies before shipping.
The current packaging script does not explicitly copy the NeMo and
FastCluster notices. [Build script](https://github.com/FluidInference/text-processing-rs/blob/v0.3.4/build-xcframework.sh) · [Cargo.lock](https://github.com/FluidInference/text-processing-rs/blob/v0.3.4/Cargo.lock) · [Notice](https://github.com/FluidInference/text-processing-rs/blob/v0.3.4/NOTICE) · [Third-party licenses](https://github.com/FluidInference/text-processing-rs/blob/v0.3.4/THIRD-PARTY-LICENSES.md).

## Models and other downloads

These are separate, user-initiated downloads with their own terms. The
current script has no model-weight copy step. An installer must be checked
against its actual contents before making a redistribution claim.

| Model family | Publisher evidence and remaining scope |
| --- | --- |
| Parakeet V2, V3, Ultra, small, Japanese and phrase booster | FluidInference model cards identify `CC-BY-4.0`. The pinned FluidAudio registry selects the repos. Preserve original and conversion attribution for any redistribution and record the revision and each included tokenizer or auxiliary artifact. [V2](https://huggingface.co/FluidInference/parakeet-tdt-0.6b-v2-coreml) · [V3](https://huggingface.co/FluidInference/parakeet-tdt-0.6b-v3-coreml) · [Ultra](https://huggingface.co/FluidInference/parakeet-ultra-coreml) · [Small](https://huggingface.co/FluidInference/parakeet-tdt-ctc-110m-coreml) · [Japanese](https://huggingface.co/FluidInference/parakeet-0.6b-ja-coreml) · [Booster](https://huggingface.co/FluidInference/parakeet-ctc-110m-coreml) |
| Cohere Transcribe March 2026, 2.0 and 2.0 Nano | Conversion cards at the revisions observed during this review declare `Apache-2.0`. Check the actual download revision and separate encoder, decoder, vocabulary and tokenizer files if redistribution is proposed. [March 2026](https://huggingface.co/FluidInference/cohere-transcribe-03-2026-coreml/tree/e1ce10d4cae2ca9a8b36cef5786fa3660f070050) · [2.0](https://huggingface.co/FluidInference/cohere-transcribe-2.0-coreml/tree/3f6bb6d6f043ce1b3f642a1e879f3aea01ece01c) · [Nano](https://huggingface.co/FluidInference/cohere-transcribe-2.0-nano-coreml/tree/e7abe35295a4d6e7cea3d8c81655f7223f10b31f) |
| Whisper and SpeakerKit | Whisper Core ML family card lists `MIT`. Check each selected Whisper variant and its separate tokenizer repository before resharing. SpeakerKit weights are pinned to `556fc52` and listed as `CC-BY-4.0`. Retain the original weights’ component notices. [Whisper](https://huggingface.co/argmaxinc/whisperkit-coreml) · [SpeakerKit](https://huggingface.co/argmaxinc/speakerkit-coreml/tree/556fc52a13327837688f02289457cded017802e9) |
| Qwen 3.5 2B GGUF | The pinned conversion card lists `Apache-2.0`, as does the source model card. The quantization is a user-initiated download with a pinned revision and SHA-256 in ScribWave. [Conversion](https://huggingface.co/unsloth/Qwen3.5-2B-GGUF/tree/f6d5376be1edb4d416d56da11e5397a961aca8ae) · [Original](https://huggingface.co/Qwen/Qwen3.5-2B) |
| macOS recognition, system audio and external helpers | System speech and sound assets stay in macOS. The scripts do not bundle the optional separately downloaded yt-dlp executable. Its source project and any prebuilt binary’s linked dependencies need their own review if ScribWave ever mirrors or bundles one. [yt-dlp licenses](https://github.com/yt-dlp/yt-dlp#licensing) |

## Source, artwork and distribution

- Preserve copied code notices and developer resource provenance separately.
  The adaptation inventory includes BetterShot, Muesli, AudioCap, Scribe,
  the Argmax tokenizer, and other imported material. The scripts contain
  historical references to the former build workflow. The actual release
  and update-test scripts are disabled. [Source adaptation inventory](../oss-reuse.md) · [Developer skills provenance](../skills.md).
- ScribWave’s native icon is drawn in the SwiftUI sources. The concept PNG
  is a development reference and the packager does not copy it. Record
  the concept’s creation and redistribution permission before treating it
  as a released brand asset. Historical screenshots and the archived
  frontend are outside the app bundle. Some old frontend snippets lack
  clear provenance, and their separate `pnpm-lock.yaml` dependencies
  have not been qualified. Keep these outside the maintained release or
  resolve their rights without rewriting history. [Historical asset notes](../oss-reuse.md).
- App packaging must carry the complete applicable notices, not just the
  primary license of each framework. Review the SwiftPM resource output
  and embedded framework/helper inventory on both shipped architectures.
  Preserve the source for the selected dependencies, any patches and
  the scripts necessary to produce and install the shipped version.
- Use a release audit of the assembled artifact to close these questions.
  The source carries both the historical Apache notices and the native GPLv3 notice. The packaging script copies key source notices. Verify the remaining notices and Corresponding Source against the assembled binary before release. No statement of overall GPL compliance
  is made by this audit.

## Reproducibility notes

The text at `LICENSES/GPL-3.0-only.txt` is the [GNU copy](https://www.gnu.org/licenses/gpl-3.0.txt)
with SHA-256 `3972dc9744f6499f0f9b2dbf76696f2ae7ad8af9b23dde66d6af86c9dfb36986`.
The [SPDX registry](https://spdx.org/licenses/GPL-3.0-only.html) lists
`GPL-3.0-only` as the current identifier for version 3 alone.
`LICENSES/Apache-2.0.txt` matches the original `9e7ce8ef:LICENSE` byte-for-byte.
