#!/bin/bash
# Builds build/TileHere.app. Pass "install" to also copy it to /Applications.
set -euo pipefail
cd "$(dirname "$0")"

swift build -c release
APP=build/TileHere.app
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp .build/release/TileHere "$APP/Contents/MacOS/TileHere"
cp Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
codesign --force --sign - "$APP"
echo "Built $APP"

if [[ "${1:-}" == "install" ]]; then
    pkill -x TileHere && while pgrep -x TileHere >/dev/null; do sleep 0.1; done || true
    rm -rf /Applications/TileHere.app
    cp -R "$APP" /Applications/
    open /Applications/TileHere.app
    echo "Installed to /Applications/TileHere.app"
fi
