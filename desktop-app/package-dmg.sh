#!/bin/bash
# Package an existing universal build with a relocatable subset of CPython.
set -euo pipefail
app_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
if [[ $# != 2 ]]; then
    echo "Usage: $0 <universal yi2.app> <python-3.13.17-macos11.pkg>" >&2
    exit 2
fi
source_app="$1"
pkg="$2"
expected="3053592af66128269efab37fe7851a4894920b27c442aeec99ce4d34d17c07e3"
[[ "$(shasum -a 256 "$pkg" | cut -d' ' -f1)" == "$expected" ]] || {
    echo "Unexpected Python package SHA-256" >&2
    exit 1
}
pkgutil --check-signature "$pkg"
codesign --verify --deep --strict "$source_app"
lipo "$source_app/Contents/MacOS/UIUXProMax" -verify_arch arm64 x86_64
version="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$source_app/Contents/Info.plist")"
mkdir -p "$app_dir/.build" "$app_dir/dist"
stage="$(mktemp -d "$app_dir/.build/release.XXXXXX")"
trap 'rm -rf "$stage"' EXIT
image="$stage/image"
app="$image/yi2.app"
runtime="$app/Contents/Resources/Python"
stdlib="$runtime/lib/python3.13"
filename="yi2-$version-universal.dmg"
mkdir "$image"
ditto --norsrc --noextattr "$source_app" "$app"
pkgutil --expand-full "$pkg" "$stage/expanded"
python="$stage/expanded/Python_Framework.pkg/Payload/Versions/3.13"
lib="$python/lib/python3.13"

mkdir -p "$runtime/bin" "$stdlib/lib-dynload"
cp "$python/Resources/Python.app/Contents/MacOS/Python" "$runtime/bin/python3"
cp "$python/Python" "$runtime/lib/libpython3.13.dylib"
cp "$lib/LICENSE.txt" "$runtime/LICENSE.txt"
printf '%s\n' 'CPython 3.13.17, Python Software Foundation' \
    'https://www.python.org/downloads/release/python-31317/' \
    'yi2 includes a subset of the standard library. The interpreter and shared library' \
    'use bundle-relative paths and local signatures. No system Python is installed.' > "$runtime/NOTICE.txt"
cp "$lib/"*.py "$stdlib/"
for folder in encodings json collections importlib re html urllib zipfile pathlib; do
    rsync -r --exclude '__pycache__' --exclude '*.pyc' "$lib/$folder" "$stdlib/"
done
for module in _json _csv _heapq math zlib _bisect _random _sha2 unicodedata _datetime _struct binascii _contextvars _opcode; do
    cp "$lib/lib-dynload/$module.cpython-313-darwin.so" "$stdlib/lib-dynload/"
done

install_name_tool -id @loader_path/libpython3.13.dylib "$runtime/lib/libpython3.13.dylib"
install_name_tool -change /Library/Frameworks/Python.framework/Versions/3.13/Python \
    @executable_path/../lib/libpython3.13.dylib "$runtime/bin/python3"
for binary in "$stdlib/lib-dynload/"*.so "$runtime/lib/libpython3.13.dylib" "$runtime/bin/python3"; do
    lipo "$binary" -verify_arch arm64 x86_64
    codesign --force --sign - "$binary"
    codesign --verify --strict "$binary"
done
codesign --force --sign - "$app"
codesign --verify --deep --strict --all-architectures "$app"
env -i PATH=/nonexistent HOME="$stage" TMPDIR="$stage" "$runtime/bin/python3" -B -I -S -X utf8 \
    "$app/Contents/Resources/Engine/scripts/search.py" --design-system --json --persist --preview \
    --output-dir "$stage" --project-name=yi2 -- "internal operations dashboard" > "$stage/result.json"
test -s "$stage/design-system/yi2/MASTER.md"
test -s "$stage/design-system/yi2/preview.html"

ln -s /Applications "$image/Applications"
cp "$app_dir/INSTALL.txt" "$image/安装说明.txt"
hdiutil create -quiet -srcfolder "$image" -volname "yi2 $version" -fs HFS+ -format UDZO \
    -imagekey zlib-level=9 "$stage/$filename"
hdiutil verify -quiet "$stage/$filename"
mv "$stage/$filename" "$app_dir/dist/$filename"
cd "$app_dir/dist"
shasum -a 256 "$filename" | tee "$filename.sha256"
