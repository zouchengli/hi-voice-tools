#!/bin/bash
set -eu
cd "$(dirname "$0")"
source ./env.sh
app="Build/Hi Voice Tools.app"
if [[ "$#" -gt 0 ]]; then
    if [[ "$#" -ne 1 || "$1" != "--universal" ]]; then
        echo "Usage: ./build.sh [--universal]" >&2
        exit 2
    fi
    app="Build/Release/Hi Voice Tools.app"
fi
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
exe="$app/Contents/MacOS/HiVoiceTools"
sources=(Sources/*.swift Sources/RecorderBadge/*.swift)
if [[ "$#" -eq 1 ]]; then
    for arch in arm64 x86_64; do
        compile -O -Xfrontend -no-serialize-debugging-options "${sources[@]}" -o "Build/Release/HiVoiceTools-$arch"
    done
    /usr/bin/lipo -create Build/Release/HiVoiceTools-{arm64,x86_64} -output "$exe"
    for cpu in arm64 x86_64; do /usr/bin/lipo "$exe" -verify_arch "$cpu"; done
else
    compile -O "${sources[@]}" -o "$exe"
fi
/usr/bin/install -m 755 hi-voice-tools "$app/Contents/Resources/hi-voice-tools"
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
