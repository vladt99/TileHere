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
# Ad-hoc by default. Ad-hoc signatures change on every build, so macOS forgets the
# Accessibility permission. For a stable identity, create a .signing.env (gitignored) with
# SIGN_IDENTITY="<cert name>" and optionally SIGN_KEYCHAIN / SIGN_KEYCHAIN_PASSWORD_FILE.
SIGN_IDENTITY=-
SIGN_ARGS=()
[[ -f .signing.env ]] && source .signing.env
if [[ -n ${SIGN_KEYCHAIN:-} ]]; then
    if [[ -n ${SIGN_KEYCHAIN_PASSWORD_FILE:-} ]]; then
        # Fed to `security -i` on stdin (printf is a builtin), so the password never shows up in `ps`.
        PW="$(<"$SIGN_KEYCHAIN_PASSWORD_FILE")"
        printf 'unlock-keychain -p "%s" "%s"\n' "$PW" "$SIGN_KEYCHAIN" | security -i >/dev/null
        unset PW
    fi
    SIGN_ARGS=(--keychain "$SIGN_KEYCHAIN")
fi
codesign --force --sign "$SIGN_IDENTITY" ${SIGN_ARGS[@]+"${SIGN_ARGS[@]}"} "$APP"
echo "Built $APP"

if [[ "${1:-}" == "install" ]]; then
    pkill -x TileHere && while pgrep -x TileHere >/dev/null; do sleep 0.1; done || true
    rm -rf /Applications/TileHere.app
    cp -R "$APP" /Applications/
    open /Applications/TileHere.app
    echo "Installed to /Applications/TileHere.app"
fi
