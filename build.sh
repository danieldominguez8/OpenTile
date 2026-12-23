#!/bin/bash
set -eu
cd "$(dirname "$0")"
swift build -c release
app="$PWD/dist/OpenTile.app"
mkdir -p "$app/Contents/MacOS"
cp "$(swift build -c release --show-bin-path)/OpenTile" "$app/Contents/MacOS/"
scripts/resources "$app"
identity="$(security find-identity -v -p codesigning | awk '/"Apple Development:/ {print $2; exit}')"
codesign --force --sign "${OPENTILE_SIGN_IDENTITY:-${identity:--}}" "$app"
codesign --verify --strict "$app"
