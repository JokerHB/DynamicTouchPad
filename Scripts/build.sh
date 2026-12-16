#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
name=DynamicTouchPad
version=$(plutil -extract CFBundleShortVersionString raw Info.plist)
# File providers can add Finder metadata that invalidates strict signing checks.
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
app="$stage/$name.app"
mkdir -p .build "$app/Contents/"{MacOS,Resources} dist
export CLANG_MODULE_CACHE_PATH="$PWD/.build/cache"
xcrun swiftc Scripts/Icon.swift -o .build/icon
.build/icon "$app/Contents/Resources/AppIcon.icns"
cp -X Info.plist "$app/Contents/"
for arch in arm64 x86_64; do
    xcrun swiftc -swift-version 5 -O -whole-module-optimization -target "$arch-apple-macos13.0" Sources/*.swift -o ".build/$name-$arch"
done
xcrun lipo -create .build/$name-{arm64,x86_64} -output "$app/Contents/MacOS/$name"
codesign --force --sign - "$app"
codesign --verify --strict --verbose "$app"
zip="$name-$version-universal.zip"
ditto -c -k --norsrc --keepParent "$app" "dist/$zip"
ditto -x -k "dist/$zip" "$stage/check"
codesign --verify --strict --all-architectures "$stage/check/$name.app"
(cd dist && shasum -a 256 "$zip" | tee "$zip.sha256")
