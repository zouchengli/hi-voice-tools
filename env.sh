#!/bin/bash
set -eu
# Use the selected Xcode or Command Line Tools, including non-default paths.
export SDKROOT="$(/usr/bin/xcrun --sdk macosx --show-sdk-path)"
export SWIFT_MODULECACHE_PATH="$PWD/Build/Modules"
export CLANG_MODULE_CACHE_PATH="$SWIFT_MODULECACHE_PATH"
mkdir -p "$SWIFT_MODULECACHE_PATH"
arch=$(/usr/bin/uname -m)
case "$arch" in
    arm64|x86_64) ;;
    *) echo "Unsupported architecture: $arch" >&2; exit 1 ;;
esac
compile() {
    /usr/bin/xcrun --sdk macosx swiftc -swift-version 5 -sdk "$SDKROOT" \
        -module-cache-path "$SWIFT_MODULECACHE_PATH" -target "$arch-apple-macosx14.0" "$@"
}
