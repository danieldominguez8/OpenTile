#!/bin/bash
set -eu
cd "$(dirname "$0")"
swift build -c release
app="$PWD/dist/OpenTile.app"
mkdir -p "$app/Contents/MacOS"
cp "$(swift build -c release --show-bin-path)/OpenTile" "$app/Contents/MacOS/"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleIconFile</key><string>OpenTile</string>
<key>CFBundleExecutable</key><string>OpenTile</string>
<key>CFBundleIdentifier</key><string>community.opentile.mac</string>
<key>CFBundleName</key><string>OpenTile</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>0.3.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>13.0</string>
<key>LSUIElement</key><true/>
</dict></plist>
PLIST
mkdir -p dist/OpenTile.iconset "$app/Contents/Resources"
swift Artwork/Icon.swift
iconutil -c icns dist/OpenTile.iconset -o "$app/Contents/Resources/OpenTile.icns"
identity="$(security find-identity -v -p codesigning | awk '/"Apple Development:/ {print $2; exit}')"
codesign --force --sign "${OPENTILE_SIGN_IDENTITY:-${identity:--}}" "$app"
codesign --verify --strict "$app"
