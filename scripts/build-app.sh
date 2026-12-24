#!/bin/bash
# Modified for ScribWave. See NOTICE.
set -euo pipefail
cd "$(dirname "$0")/.."
configuration="${1:-debug}"
architecture="${2:-$(uname -m)}"
if [[ $# -gt 2 || ( "$configuration" != debug && "$configuration" != release ) || ( "$architecture" != arm64 && "$architecture" != x86_64 ) ]]; then
    echo 'Usage: scripts/build-app.sh [debug|release] [arm64|x86_64]' >&2
    exit 2
fi
scratch="${SCRIBWAVE_BUILD_DIR:-$PWD/.build}"
mkdir -p "$scratch"
scratch="$(cd "$scratch" && pwd -P)"
python3 scripts/localization.py check
swift build -j 2 --scratch-path "$scratch" -c "$configuration" --arch "$architecture" --product ScribWave
binary_dir="$(swift build -j 2 --scratch-path "$scratch" -c "$configuration" --arch "$architecture" --show-bin-path)"
app="$binary_dir/ScribWave.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" "$app/Contents/Frameworks"
# SwiftPM checkout licenses/resources can be read-only after the first copy.
chmod -R u+w "$app"
cp "$binary_dir/ScribWave" "$app/Contents/MacOS/ScribWave"
cp Resources/Info.plist "$app/Contents/Info.plist"
version="$(tr -d '[:space:]' < VERSION)"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $version" "$app/Contents/Info.plist"
icon_sources=(Sources/BetterWispr/Design/BrandMark.swift scripts/render-app-icon.swift)
icon="$scratch/AppIcon.icns"
if [[ ! -f "$icon" || "${icon_sources[0]}" -nt "$icon" || "${icon_sources[1]}" -nt "$icon" ]]; then
    icon_work="$(mktemp -d "$scratch/scribwave-icon.XXXXXX")"
    trap 'rm -rf "$icon_work"' EXIT
    iconset="$icon_work/AppIcon.iconset"
    swiftc -parse-as-library "${icon_sources[@]}" -o "$icon_work/render-app-icon"
    "$icon_work/render-app-icon" "$iconset"
    iconutil -c icns "$iconset" -o "$icon"
fi
cp "$icon" "$app/Contents/Resources/AppIcon.icns"
rm -rf "$app/Contents/Resources/Licenses" "$app/Contents/Resources/ScribWave_BetterWispr.bundle" "$app/Contents/Resources/ScribWave_BetterWisprCore.bundle" "$app/Contents/MacOS/ScribWave_BetterWisprCore.bundle" "$app/Contents/MacOS/FluidAudio_FluidAudio.bundle" "$app/Contents/MacOS/ScribWave_BetterWispr.bundle" "$app/Contents/Frameworks/Sparkle.framework" "$app/Contents/Frameworks/llama.framework"
ditto "$binary_dir/Sparkle.framework" "$app/Contents/Frameworks/Sparkle.framework"
ditto "$binary_dir/llama.framework" "$app/Contents/Frameworks/llama.framework"
rm -rf "$app/Contents/Frameworks/Sparkle.framework/Versions/B/XPCServices" "$app/Contents/Frameworks/Sparkle.framework/XPCServices"
mkdir -p "$app/Contents/Resources/Licenses"
cp LICENSE "$app/Contents/Resources/Licenses/GPL-3.0-only.txt"
cp LICENSES/Apache-2.0.txt "$app/Contents/Resources/Licenses/LICENSE-Apache-2.0.txt"
cp COPYRIGHT.md "$app/Contents/Resources/Licenses/COPYRIGHT.md"
ditto LICENSES/third-party "$app/Contents/Resources/Licenses/AdaptedSource"
cp Resources/Licenses/codex-asr-MIT.txt "$app/Contents/Resources/Licenses/codex-asr-MIT.txt"
cp "$scratch/checkouts/argmax-oss-swift/LICENSE" "$app/Contents/Resources/Licenses/Argmax-MIT.txt"
cp "$scratch/checkouts/argmax-oss-swift/NOTICES" "$app/Contents/Resources/Licenses/Argmax-NOTICES.txt"
cp "$scratch/checkouts/FluidAudio/LICENSE" "$app/Contents/Resources/Licenses/FluidAudio-Apache-2.0.txt"
cp "$scratch/checkouts/swift-argument-parser/LICENSE.txt" "$app/Contents/Resources/Licenses/Swift-Argument-Parser-Apache-2.0.txt"
cp "$scratch/checkouts/Sparkle/LICENSE" "$app/Contents/Resources/Licenses/Sparkle-MIT.txt"
cp "$scratch/checkouts/llama.swift/LICENSE.md" "$app/Contents/Resources/Licenses/llama.swift-MIT.txt"
cp Resources/Licenses/llama.cpp-MIT.txt "$app/Contents/Resources/Licenses/llama.cpp-MIT.txt"
# SwiftPM resources from speech/tokenizer dependencies must travel with the app.
for resource in "$binary_dir"/*.bundle; do
    [[ -d "$resource" ]] || continue
    cp -R "$resource" "$app/Contents/Resources/"
    [[ "$(basename "$resource")" == FluidAudio_* || "$(basename "$resource")" == ScribWave_BetterWisprCore.bundle || "$(basename "$resource")" == ScribWave_BetterWispr.bundle ]] && continue
    cp -R "$resource" "$app/Contents/MacOS/"
done
python3 scripts/localization.py package "$app"
cp NOTICE "$app/Contents/Resources/Licenses/NOTICE"
echo "$app"
