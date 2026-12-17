#!/bin/bash
set -euo pipefail

app_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
repo_dir="$app_dir/../repo"
engine_dir="$repo_dir/src/ui-ux-pro-max"
dist_dir="${YI2_DIST_DIR:-$app_dir/dist}"
app_name="$(/usr/libexec/PlistBuddy -c 'Print CFBundleName' "$app_dir/Info.plist").app"
destination="$dist_dir/$app_name"
target="$(uname -m)-apple-macosx13.0"

mkdir -p "$app_dir/.build" "$dist_dir"
stage="$(mktemp -d "$app_dir/.build/package.XXXXXX")"

cleanup_stage() {
    if [[ -d "$stage/previous.app" && ! -e "$destination" ]]; then
        if ! mv "$stage/previous.app" "$destination"; then
            printf 'Previous build is available at %s\n' "$stage/previous.app" >&2
            return
        fi
    fi
    rm -rf "$stage"
}
trap cleanup_stage EXIT

bundle="$stage/$app_name"
contents="$bundle/Contents"
resources="$contents/Resources"
mkdir -p "$contents/MacOS" "$resources/Engine/scripts"
cp "$app_dir/Info.plist" "$contents/Info.plist"
cp "$repo_dir/LICENSE" "$resources/Engine/LICENSE"
cp -R "$engine_dir/data" "$resources/Engine/data"
for script in core design_system preview reasoning_contract search; do
    cp "$engine_dir/scripts/$script.py" "$resources/Engine/scripts/"
done

xcrun swiftc -target "$target" -module-cache-path "$stage/modules" -O \
    "$app_dir/MakeIcon.swift" -o "$stage/make-icon"
"$stage/make-icon" "$resources/AppIcon.icns"

architectures=("$(uname -m)")
if [[ "${YI2_UNIVERSAL:-0}" == 1 ]]; then
    architectures=(arm64 x86_64)
fi
slices=()
for cpu in "${architectures[@]}"; do
    binary="$stage/UIUXProMax-$cpu"
    xcrun swiftc -target "$cpu-apple-macosx13.0" -module-cache-path "$stage/modules" -O -parse-as-library \
        -file-prefix-map "$app_dir=desktop-app" \
        "$app_dir/App.swift" "$app_dir/Engine.swift" "$app_dir/Visuals.swift" \
        -o "$binary"
    slices+=("$binary")
done
xcrun lipo -create "${slices[@]}" -output "$contents/MacOS/UIUXProMax"

plutil -lint "$contents/Info.plist"
codesign --sign - "$bundle"
codesign --verify --strict "$bundle"

if [[ -e "$destination" || -L "$destination" ]]; then
    if [[ -L "$destination" ]] || [[ "$(/usr/libexec/PlistBuddy -c 'Print CFBundleIdentifier' \
        "$destination/Contents/Info.plist" 2>/dev/null)" != "local.uiuxpromax.workbench" ]]; then
        printf 'Cannot replace an unrecognized app at %s\n' "$destination" >&2
        exit 1
    fi
    mv "$destination" "$stage/previous.app"
fi

mv "$bundle" "$destination"
printf '%s\n' "$destination"
