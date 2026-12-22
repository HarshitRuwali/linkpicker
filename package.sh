#!/bin/bash
# Builds every package into dist/. Needs Docker; the Mac package also needs a Mac with Xcode.
set -euo pipefail
cd "$(dirname "$0")"
rm -rf dist
docker build -q -t linkpicker-packaging packaging
docker run --rm --network none -v "$PWD:/src" linkpicker-packaging /src/packaging/build-linux-windows.sh
[[ "$(uname)" != Darwin ]] || macos/build.sh dmg
ls -lh dist
