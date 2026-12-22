#!/bin/sh
# Installs LinkPicker for the current user. Needs PyGObject and GTK 4 from your distro.
set -eu
cd "$(dirname "$0")"
data="${XDG_DATA_HOME:-$HOME/.local/share}"
python3 linkpicker --self-check
install -Dm755 linkpicker "$HOME/.local/bin/linkpicker"
install -Dm644 local.linkpicker.svg "$data/icons/hicolor/scalable/apps/local.linkpicker.svg"
mkdir -p "$data/applications"
# Full path, because ~/.local/bin isn't on every desktop's PATH.
sed "s|^Exec=linkpicker|Exec=\"$HOME/.local/bin/linkpicker\"|" local.linkpicker.desktop > "$data/applications/local.linkpicker.desktop"
update-desktop-database "$data/applications"
echo "Installed. Open LinkPicker from your app menu to make it the default browser."
