#!/bin/bash
# macos/build.sh          build and self-check build/LinkPicker.app
# macos/build.sh install  also move it to /Applications and open it
# macos/build.sh dmg      also package it as dist/LinkPicker-<version>-macos.dmg
set -euo pipefail
cd "$(dirname "$0")/.."
version=$(cat VERSION)

app=build/LinkPicker.app
rm -rf build
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources" build/icon.iconset
cp macos/Info.plist "$app/Contents/"
plutil -replace CFBundleShortVersionString -string "$version" "$app/Contents/Info.plist"
plutil -replace CFBundleVersion -string "$version" "$app/Contents/Info.plist"

# The slow part, so both run at once, alongside the icons.
compiles=()
for arch in arm64 x86_64; do
    swiftc -O -swift-version 5 -target $arch-apple-macos15.0 macos/main.swift -o "build/LinkPicker-$arch" &
    compiles+=($!)
done

for size in 16 32 128 256 512; do
    sips -z $size $size assets/icon.png --out "build/icon.iconset/icon_${size}x${size}.png" >/dev/null
    sips -z $((size * 2)) $((size * 2)) assets/icon.png --out "build/icon.iconset/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns build/icon.iconset -o "$app/Contents/Resources/LinkPicker.icns"

for pid in "${compiles[@]}"; do wait "$pid"; done   # a bare wait would hide a failed compile
lipo -create build/LinkPicker-arm64 build/LinkPicker-x86_64 -output "$app/Contents/MacOS/LinkPicker"
codesign --force --sign - "$app"
"$app/Contents/MacOS/LinkPicker" --self-check

case "${1:-}" in
install)
    pkill -x LinkPicker || true
    rm -rf /Applications/LinkPicker.app
    mv "$app" /Applications/   # move, not copy: two copies would both register with macOS
    open /Applications/LinkPicker.app
    ;;
dmg)
    mkdir -p build/dmg dist
    mv "$app" build/dmg/
    ln -s /Applications build/dmg/Applications
    hdiutil create -quiet -ov -format UDZO -volname LinkPicker -srcfolder build/dmg "dist/LinkPicker-$version-macos.dmg"
    rm -rf build
    ;;
esac
