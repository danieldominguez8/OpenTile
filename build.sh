#!/bin/bash
set -eu
cd "$(dirname "$0")"
swift build -j 3 -c release
app="$PWD/dist/OpenTile.app"
mkdir -p "$app/Contents/MacOS"
cp "$(swift build -c release --show-bin-path)/OpenTile" "$app/Contents/MacOS/"
scripts/resources "$app"
values=$(find "$PWD/.build" -ipath '*/release/*' \( -name 'OpenTile-primary.swiftconstvalues' -o -name 'Commands.swiftconstvalues' \) -print -quit)
if [[ -n "$values" ]]; then scripts/intents "$app" "$values"; fi
identity="$(security find-identity -v -p codesigning | awk '/"Apple Development:/ {print $2; exit}')"
codesign --force --sign "${OPENTILE_SIGN_IDENTITY:-${identity:--}}" "$app"
codesign --verify --strict "$app"
