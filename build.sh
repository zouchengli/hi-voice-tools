#!/bin/bash
set -eu
cd "$(dirname "$0")"
source ./env.sh
app="Build/Hi Voice Tools.app"
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
compile -O Sources/*.swift Sources/RecorderBadge/*.swift -o "$app/Contents/MacOS/HiVoiceTools"
cp Resources/AppIcon.icns "$app/Contents/Resources/"
cp Info.plist "$app/Contents/"
for locale in Resources/*.lproj; do
    target="$app/Contents/Resources/$(basename "$locale")"
    mkdir -p "$target"
    /usr/bin/plutil -lint "$locale"/*.strings
    cp "$locale"/*.strings "$target/"
done
/usr/bin/plutil -lint "$app/Contents/Info.plist"
/usr/bin/codesign --force --sign - --timestamp=none "$app"
/usr/bin/codesign --verify --deep --strict --verbose=2 "$app"
