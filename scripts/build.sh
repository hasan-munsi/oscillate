#!/bin/bash
# Builds a universal, ad-hoc-signed Oscillate.app.
#   sudo xcode-select -s /Applications/Xcode.app   # needs full Xcode, not just CLT
set -euo pipefail
cd "$(dirname "$0")/.."
BUILD="$PWD/build"
VERSION="$(grep -m1 'MARKETING_VERSION = ' Oscillate.xcodeproj/project.pbxproj | sed 's/.*= *//; s/;//')"

rm -rf "$BUILD"; mkdir -p "$BUILD"
echo "==> Archiving Oscillate $VERSION"
xcodebuild -project Oscillate.xcodeproj -scheme Oscillate -configuration Release \
  -arch x86_64 -arch arm64 ONLY_ACTIVE_ARCH=NO \
  -archivePath "$BUILD/App.xcarchive" \
  -derivedDataPath "$BUILD/DerivedData" \
  archive

cp -R "$BUILD/App.xcarchive/Products/Applications/Oscillate.app" "$BUILD/"
echo "==> Linked libraries (system frameworks only)"
otool -L "$BUILD/Oscillate.app/Contents/MacOS/Oscillate" | sed 1d | grep -vE '/System/|/usr/lib/' || echo "    clean"
codesign --verify --strict "$BUILD/Oscillate.app" && echo "==> signature ok"
ZIP="$BUILD/Oscillate-$VERSION.zip"
/usr/bin/ditto -c -k --sequesterRsrc --keepParent "$BUILD/Oscillate.app" "$ZIP"
echo "app:    $BUILD/Oscillate.app"
echo "zip:    $ZIP"
echo "sha256: $(shasum -a 256 "$ZIP" | awk '{print $1}')"
