#!/bin/bash
# Modified for ScribWave. See NOTICE.
set -euo pipefail
cd "$(dirname "$0")/.."
configuration="${1:-debug}"
architecture="${2:-$(uname -m)}"
jobs="${SCRIBWAVE_BUILD_JOBS:-2}"
if [[ $# -gt 2 || ( "$configuration" != debug && "$configuration" != release ) || ( "$architecture" != arm64 && "$architecture" != x86_64 ) ]]; then
    echo 'Usage: scripts/build-app.sh [debug|release] [arm64|x86_64]' >&2
    exit 2
fi
if [[ ! "$jobs" =~ ^[1-9][0-9]*$ ]]; then
    echo 'SCRIBWAVE_BUILD_JOBS must be a positive integer.' >&2
    exit 2
fi
source_commit="$(git --no-optional-locks rev-parse HEAD)"
source_changes="$(git --no-optional-locks status --porcelain --untracked-files=all)"
if [[ "$configuration" == release && -n "$source_changes" ]]; then
    echo 'A release build requires a clean checkout.' >&2
    exit 1
fi
signed_channel="${SCRIBWAVE_SIGNED_UPDATE_CHANNEL:-}"
if [[ -n "$signed_channel" ]]; then
    if [[ "$configuration" != release ]]; then
        echo 'A signed update channel is accepted only for clean release builds.' >&2
        exit 1
    fi
    python3 scripts/release_updates.py "$signed_channel" >/dev/null
fi
scratch="${SCRIBWAVE_BUILD_DIR:-$PWD/.build}"
mkdir -p "$scratch"
# SwiftPM's build database keys paths by spelling. Keep the path used by swift test.
scratch="$(cd "$scratch" && pwd -L)"
unset BUILD_ALL
export LC_ALL=C
export COPYFILE_DISABLE=1
python3 scripts/packaging.py inputs
python3 scripts/localization.py check
build=(swift build --force-resolved-versions -j "$jobs" --scratch-path "$scratch" -c "$configuration" --arch "$architecture")
"${build[@]}" --product ScribWave
binary_dir="$(cd "$("${build[@]}" --show-bin-path)" && pwd -P)"
app="$binary_dir/ScribWave.app"
stage="$(mktemp -d "$binary_dir/.scribwave-package.XXXXXX")"
staged_app="$stage/ScribWave.app"
commit_lock=
cleanup() {
    if [[ -d "$stage/previous.app" && ! -e "$app" ]]; then
        mv "$stage/previous.app" "$app"
    fi
    if [[ -n "$commit_lock" ]]; then rmdir "$commit_lock"; fi
    chmod -RP u+w "$stage"
    rm -rf "$stage"
}
trap cleanup EXIT
mkdir -p "$staged_app/Contents/MacOS" "$staged_app/Contents/Resources" "$staged_app/Contents/Frameworks"
cp "$binary_dir/ScribWave" "$staged_app/Contents/MacOS/ScribWave"
cp Resources/Info.plist "$staged_app/Contents/Info.plist"
if [[ -n "$signed_channel" ]]; then
    python3 scripts/release_updates.py "$signed_channel" --configure-info "$staged_app/Contents/Info.plist"
fi
version="$(tr -d '[:space:]' < VERSION)"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $version" "$staged_app/Contents/Info.plist"
iconset="$stage/AppIcon.iconset"
swiftc -j "$jobs" -parse-as-library Sources/BetterWispr/Design/BrandMark.swift scripts/render-app-icon.swift -o "$stage/render-app-icon"
"$stage/render-app-icon" "$iconset"
iconutil -c icns "$iconset" -o "$staged_app/Contents/Resources/AppIcon.icns"

ditto "$binary_dir/Sparkle.framework" "$staged_app/Contents/Frameworks/Sparkle.framework"
ditto "$binary_dir/llama.framework" "$staged_app/Contents/Frameworks/llama.framework"
sparkle="$staged_app/Contents/Frameworks/Sparkle.framework"
chmod u+w "$sparkle" "$sparkle/Versions/B"
rm -rf "$sparkle/Versions/B/XPCServices" "$sparkle/XPCServices"

# A stray third-party bundle indicates a stale SwiftPM output or a packaging change to review.
for resource in "$binary_dir"/*.bundle; do
    [[ -d "$resource" ]] || continue
    case "${resource##*/}" in
        ScribWave_BetterWispr.bundle|ScribWave_BetterWisprCore.bundle)
            cp -R "$resource" "$staged_app/Contents/Resources/" ;;
        *) printf 'Unreviewed SwiftPM resource bundle: %s\n' "$resource" >&2; exit 1 ;;
    esac
done
python3 scripts/localization.py package "$staged_app"
python3 scripts/packaging.py notices "$scratch" "$staged_app/Contents/Resources"
verify_build_checkout() {
    if [[ "$(git --no-optional-locks rev-parse HEAD)" != "$source_commit" ||
          "$(git --no-optional-locks status --porcelain --untracked-files=all)" != "$source_changes" ]]; then
        echo 'The checkout changed during the build.' >&2
        exit 1
    fi
}
verify_build_checkout
if [[ -z "$source_changes" ]]; then
    # Release provenance is issued only after strip and the staged path scan pass.
    python3 scripts/packaging.py build-receipt "$staged_app" "$source_commit" "$configuration" "$architecture"
fi
python3 scripts/packaging.py verify "$staged_app" --arch "$architecture" --report "$stage/package-contents.json"
verify_build_checkout

# Replace the development bundle only after the staging checks have passed.
if ! mkdir "$binary_dir/.scribwave-package.lock"; then
    echo 'Another packaging process is replacing the bundle.' >&2
    exit 1
fi
commit_lock="$binary_dir/.scribwave-package.lock"
if [[ -L "$app" || ( -e "$app" && ! -d "$app" ) ]]; then
    printf 'Refusing to replace a non-directory app path: %s\n' "$app" >&2
    exit 1
fi
if [[ -e "$app" ]]; then
    mv "$app" "$stage/previous.app"
fi
mv "$staged_app" "$app"
mv "$stage/package-contents.json" "$binary_dir/ScribWave.package-contents.json"
echo "$app"
