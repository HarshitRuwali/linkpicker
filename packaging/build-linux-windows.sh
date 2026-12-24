#!/bin/bash
# Runs inside the packaging container (see package.sh). Writes to dist/.
set -euo pipefail
cd "$(dirname "$0")/.."
version=$(cat VERSION)
work=$(mktemp -d)
mkdir -p dist

rsvg-convert -w 1024 assets/icon.svg -o assets/icon.png
convert assets/icon.png -define icon:auto-resize=256,64,48,32,16 "$work/icon.ico"

# Windows
echo "[assembly: System.Reflection.AssemblyVersion(\"$version\")]" > "$work/version.cs"
mcs -target:winexe -optimize -win32icon:"$work/icon.ico" -out:"$work/LinkPicker.exe" \
    -r:System.Windows.Forms -r:System.Drawing windows/LinkPicker.cs "$work/version.cs"
mono "$work/LinkPicker.exe" --self-check
makensis -V2 -WX -DVERSION="$version" -DICON="$work/icon.ico" -DEXE="$work/LinkPicker.exe" \
    -DOUT="$PWD/dist/LinkPicker-$version-windows-setup.exe" windows/installer.nsi

# Linux .deb
python3 linux/linkpicker --self-check
desktop-file-validate linux/local.linkpicker.desktop
deb="$work/deb"
install -Dm755 linux/linkpicker "$deb/usr/bin/linkpicker"
install -Dm644 linux/local.linkpicker.desktop "$deb/usr/share/applications/local.linkpicker.desktop"
install -Dm644 assets/icon.svg "$deb/usr/share/icons/hicolor/scalable/apps/local.linkpicker.svg"
mkdir -p "$deb/DEBIAN"
cat > "$deb/DEBIAN/control" <<CONTROL
Package: linkpicker
Version: $version
Architecture: all
Maintainer: LinkPicker <linkpicker@localhost>
Depends: python3, python3-gi, gir1.2-gtk-4.0, desktop-file-utils
Section: web
Priority: optional
Description: Choose which browser opens a link
 Shows a list of your installed browsers when you click a link.
CONTROL
dpkg-deb --root-owner-group --build "$deb" "dist/linkpicker_${version}_all.deb" >/dev/null

# Linux tarball for other distros
tar="$work/linkpicker-$version"
mkdir "$tar"
cp linux/linkpicker linux/local.linkpicker.desktop linux/install.sh "$tar/"
cp assets/icon.svg "$tar/local.linkpicker.svg"
tar -C "$work" --owner=0 --group=0 -czf "dist/linkpicker-$version-linux.tar.gz" "linkpicker-$version"

# Browser extension
grep -qF "\"version\": \"$version\"" extension/manifest.json || { echo "extension/manifest.json and VERSION differ" >&2; exit 1; }
rm -f "dist/linkpicker-extension-$version.zip"
(cd extension && zip -qr "../dist/linkpicker-extension-$version.zip" manifest.json background.js)
