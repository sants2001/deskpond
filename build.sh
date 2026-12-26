#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
bundle="Deskpond.app/Contents"
mkdir -p "$bundle/MacOS" "$bundle/Resources" build/Deskpond.iconset
options=(-target arm64-apple-macos13 -module-cache-path "$PWD/build/cache")
swiftc "${options[@]}" Sources/{Game,Art,Board,Glass,Aquarium}.swift Check.swift -o build/check
cp Assets/* build/
cp Assets/* LICENSE NOTICE "$bundle/Resources/"
build/check
iconutil -c icns build/Deskpond.iconset -o "$bundle/Resources/Deskpond.icns"
swiftc "${options[@]}" -O Sources/*.swift -o "$bundle/MacOS/Deskpond"
cp Info.plist "$bundle/Info.plist"
codesign --force --sign - Deskpond.app
codesign --verify --deep --strict Deskpond.app
ditto -c -k --norsrc --noextattr --keepParent Deskpond.app Deskpond-macOS-arm64.zip
