#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"
version=$(/usr/bin/plutil -extract CFBundleShortVersionString raw Info.plist)
[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]
name="Hi Voice Tools.app"
archive="Build/Hi-Voice-Tools-$version-universal.zip"
# Build in a fresh checkout so local files and stale bundle resources cannot ship.
mkdir -p Build
stage=$(mktemp -d "$PWD/Build/package.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
git archive HEAD | /usr/bin/tar -xf - -C "$stage"
cd "$stage"
test "$version" = "$(/usr/bin/plutil -extract CFBundleShortVersionString raw Info.plist)"
./test.sh
./build.sh --universal
app="Build/Release/$name"
test "$("$app/Contents/Resources/hi-voice-tools" --version)" = "Hi Voice Tools $version"
/usr/bin/ditto -c -k --norsrc --noextattr --keepParent "$app" "$stage/package.zip"
/usr/bin/ditto -x -k "$stage/package.zip" "$stage/check"
/usr/bin/codesign --verify --deep --strict "$stage/check/$name"
for cpu in arm64 x86_64; do
    /usr/bin/lipo "$stage/check/$name/Contents/MacOS/HiVoiceTools" -verify_arch "$cpu"
done
for locale in en zh-Hans zh-Hant ja ko; do
    test -f "$stage/check/$name/Contents/Resources/$locale.lproj/Localizable.strings"
done
cd - >/dev/null
mv "$stage/package.zip" "$archive"
/usr/bin/shasum -a 256 "$archive"
