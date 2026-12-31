#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
bundle="Deskpond.app/Contents"
mkdir -p "$bundle/MacOS" "$bundle/Resources" build/Deskpond.iconset
options=(-module-cache-path "$PWD/build/cache")
host="$(uname -m)"
swiftc "${options[@]}" -target "$host-apple-macos13" Sources/{App,Game,Art,Sound,Board,Glass,Aquarium,Updates,CatchCard,CostumeScene,Costumes,PixelSwimmer,Daily,Relocation}.swift Check.swift -o build/check
cp Assets/* build/
cp Assets/* LICENSE NOTICE "$bundle/Resources/"
build/check
iconutil -c icns build/Deskpond.iconset -o "$bundle/Resources/Deskpond.icns"
for cpu in arm64 x86_64; do
    swiftc "${options[@]}" -target "$cpu-apple-macos13" -O Sources/*.swift -o "build/Deskpond-$cpu"
done
lipo -create build/Deskpond-arm64 build/Deskpond-x86_64 -output "$bundle/MacOS/Deskpond"
lipo "$bundle/MacOS/Deskpond" -verify_arch arm64
lipo "$bundle/MacOS/Deskpond" -verify_arch x86_64
cp Info.plist "$bundle/Info.plist"
codesign --force --sign - Deskpond.app
codesign --verify --deep --strict Deskpond.app
ditto -c -k --norsrc --noextattr --keepParent Deskpond.app Deskpond-macOS-universal.zip
