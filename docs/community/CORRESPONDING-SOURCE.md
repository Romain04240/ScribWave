# Sources for the arm64 package

[Français](CORRESPONDING-SOURCE.fr.md)

The private `72c475f` qualification kit contains the source at the debug
build commit, the SwiftPM revisions, the native input inventory and checksums of the
packaged files. Its manifest ties `source/` and `evidence/` to the debug
zip. Corresponding Source delivery and bit-for-bit reproduction are
separate checks.

## llama.cpp b10549

The local source archive preserves the modes and bytes of 3,443 blobs at
attested commit `b2e5e9b28b2484fbf94b543432ece638996a8b97`, verified against the
official Git tree. It covers ggml, Metal, MTMD, CMake, the build workflow,
scripts and license. The only omission, `tools/mtmd/test-2.mp3`, is referenced
by `tools/mtmd/tests.sh`. The release workflow enables MTMD and disables the
tests and tools.

The `ios-xcode` job uses Xcode 26.4 and
`./build-xcframework.sh macos ios-device`. Retain the build settings, ggml
and Metal source, license material and attestation. Compare the rebuilt
framework’s architectures, dependencies and symbols with the package
inputs. The compile from this tree remains pending.
[Attested workflow](https://github.com/ggml-org/llama.cpp/blob/b2e5e9b28b2484fbf94b543432ece638996a8b97/.github/workflows/release.yml).

## Sparkle 2.10.0 (2064)

The upstream job starts at `19041aaa4f78829c0f8765a2566cea57279a55ea` and uses
Xcode 26.6 build 17F113. The shipped framework reports macOS SDK 26.5 build
25F70. Applying the archived 2064 version patch to the CI checkout produces
the exact xcconfig at SwiftPM revision `eef1a53`. The Xcode lock includes
Swift Argument Parser 0.4.4 at `83b23d9` for Distribution tooling. Its
source is archived separately from the ScribWave SwiftPM pins.

The project runs `xcodebuild archive -scheme Sparkle` with
`BUILD_LIBRARY_FOR_DISTRIBUTION=YES` and `SKIP_INSTALL=NO`, then creates the
XCFramework. Rebuild the Release framework with arm64 and x86_64, the recipe
settings and recorded SDK in an isolated workspace. Compare Sparkle,
Autoupdate and Updater. ScribWave excludes the XPC services after copying
the framework. The Distribution target adds release tools. The upstream
`make release` target moves a tag and opens the output directory. Use the
documented build steps in the test workspace.
[Upstream run](https://github.com/sparkle-project/Sparkle/actions/runs/34788161502) ·
[Pinned XCFramework script](https://github.com/sparkle-project/Sparkle/blob/eef1a539a373c1f1a320624b1130fc5de7b2e100/Configurations/make-xcframework.sh).

## NeMo grammars

FluidInference `2e08564` embeds 18 FSTs from NVIDIA `1f12635`. The verifier
confirms their presence in the executable, SHA-256 values, CRC32 values
and OpenFst `vector/standard` version 2 headers. With zlib 1.2.12, level 6
recreates all 18 gzip files from the existing raw FSTs and original headers.

NVIDIA pins Pynini `2.1.6.post1`. Pynini's distribution specifies
OpenFst `1.8.3` with `--enable-grm`. Both source archives are verified.
The exact Python patch version and dependency versions, language casing,
custom whitelists and historical export environment remain unknown.

For the next attempt, pin Python and its dependencies on a qualification
host. Preserve the original UTF-8 lexical files and ordering. Record
locale, casing and deterministic mode. Start with NVIDIA `Normalizer`.
The candidate script writes its tagger and final verbalizer, plus
English and Hindi post-processing. Compare each raw FST hash and state count.

```sh
LC_ALL=C.UTF-8 PYTHONHASHSEED=0 python3 scripts/qualification/nemo-fst.py \
  export-candidate "$nemo_nvidia_source" "$nemo_candidate_dir" --language en --input-case cased
python3 scripts/qualification/nemo-fst.py verify "$nemo_port_archive" \
  --language en --candidate "$nemo_candidate_dir"
```

If the raw FSTs differ, compare NVIDIA's `pynini_export.py --grammars
tn_grammars` path with the direct export. Extract FAR keys
`TOKENIZE_AND_CLASSIFY`, `ALL` and `POSTPROCESSOR` before comparing.
The FAR exporter and `Normalizer` can use different verbalizers. Record
entry and arc ordering and run normalization checks before replacing an
FST. The Pynini export remains to be run.
[NVIDIA sources](https://github.com/NVIDIA/NeMo-text-processing/tree/1f1263579fe57ba7ed783cad3dddee710fcc5064) ·
[FluidInference notes](https://github.com/FluidInference/text-processing-rs/blob/2e0856474b82fd0a8b6f8d1820639b999331c7fe/docs/NEMO_PARITY.md).

## Before distribution

Record the validated recipes, patches and sources for the final package.
Keep build and installation scripts, notices, link maps and package checksums.
Apple's notarization and stapling tools are available on the Mac. Once the
ScribWave identity is approved, sign the helpers, frameworks and app in
that order with the required entitlements. Verify each signature. Notarize
the final container, staple where the format supports it, and check the
result in an isolated macOS session. Deliver the complete source archive
and SHA-256 alongside the final package. This qualification inspected the
debug package and source inputs.
[Desktop check](PREVIEW-QUALIFICATION.md) ·
[Apple notarization](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution).
