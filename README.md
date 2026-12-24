# LinkPicker

[![Packages](https://github.com/HarshitRuwali/linkpicker/actions/workflows/packages.yml/badge.svg?branch=main)](https://github.com/HarshitRuwali/linkpicker/actions/workflows/packages.yml)

Choose which browser opens a link. Click a link in any app and LinkPicker lists the browsers installed on your
computer, so unfamiliar links can go to a throwaway browser and trusted ones to your main browser.
Runs on macOS, Windows and Linux.

## Install

Download the file for your system from the [latest release](https://github.com/HarshitRuwali/linkpicker/releases/latest):

| System | File | How |
| --- | --- | --- |
| macOS 15 or later | `LinkPicker-<version>-macos.dmg` | Drag LinkPicker to Applications and open it. Click **Make Default…** and confirm. |
| Windows 10 (1903 or later) and 11 | `LinkPicker-<version>-windows-setup.exe` | Run it. When Settings opens, choose LinkPicker for HTTP and HTTPS. |
| Ubuntu 24.04, Debian 12 and later | `linkpicker_<version>_all.deb` | `sudo apt install ./linkpicker_<version>_all.deb`, open LinkPicker, click **Make Default**. |
| Other Linux | `linkpicker-<version>-linux.tar.gz` | Unpack it, run `./install.sh`, open LinkPicker, click **Make Default**. Needs Python 3, PyGObject and GTK 4. |

You can also [build the packages yourself](#develop).

The packages aren't signed by a registered developer, so macOS and Windows warn or block when you download them
on another computer. On macOS, allow it in System Settings > Privacy & Security. On Windows, click **More info > Run anyway**.

## Use

Click a link in any app that isn't a browser, then pick a browser with the mouse or its number. Press Esc to open nothing.

To right-click links on web pages, install the extension in Chrome or another Chromium browser. Download
`linkpicker-extension-<version>.zip` from the [latest release](https://github.com/HarshitRuwali/linkpicker/releases/latest)
and unzip it somewhere permanent. Open `chrome://extensions`, turn on Developer mode, click **Load unpacked** and select
the unzipped folder. Then use right-click > **Open Link With…**. The browser may ask for permission to open LinkPicker.

On macOS, apps that support Services also offer right-click > Services > Open Link With….

Clicking a link inside a browser stays in that browser. The extension doesn't support Firefox or Safari.

## Remove

Choose another default browser first.

- **macOS:** delete `/Applications/LinkPicker.app`.
- **Windows:** uninstall LinkPicker in Settings > Apps.
- **Debian or Ubuntu:** `sudo apt remove linkpicker`.
- **Other Linux:** delete `~/.local/bin/linkpicker`, `~/.local/share/applications/local.linkpicker.desktop` and
  `~/.local/share/icons/hicolor/scalable/apps/local.linkpicker.svg`.

## Develop

Each platform has its own small app: `macos/main.swift`, `windows/LinkPicker.cs` and `linux/linkpicker`.

- `./package.sh` builds and self-checks every package into `dist/`. It needs Docker. The Mac package is only built on a
  Mac, and needs Xcode 27.
- `macos/build.sh install` builds the Mac app and installs it on this Mac.
- `linux/linkpicker --self-check` checks link handling and lists the browsers found.
- The version number is in `VERSION` and `extension/manifest.json`. The build fails if they differ.

The [Packages workflow](.github/workflows/packages.yml) builds all of them for every pull request and every push to
`main`, and attaches them to the run.

To release, change the version number, merge to `main`, then push a matching tag such as `v0.1.0`. The workflow builds the
packages again and publishes them as a GitHub release.
