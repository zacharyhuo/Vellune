#!/bin/bash
# Build a universal, ad-hoc signed preview. No signing certificates are read
# from the login Keychain or added to a CI machine.
set -euo pipefail
cd "$(dirname "$0")/.."
derived="${DERIVED_DATA:-$PWD/.build-products}"
out="${OUTPUT_DIR:-$PWD/dist}"
mkdir -p "$out"
xcodebuild -project Vellune.xcodeproj -scheme Vellune \
  -configuration Release -destination 'generic/platform=macOS' \
  -derivedDataPath "$derived" -skipMacroValidation \
  ONLY_ACTIVE_ARCH=NO ARCHS="arm64 x86_64" \
  CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= build
app="$derived/Build/Products/Release/Vellune.app"
binary="$app/Contents/MacOS/Vellune"
xcrun lipo "$binary" -archs
xcrun lipo "$binary" -verify_arch arm64 x86_64
codesign --verify --strict --deep --verbose=2 "$app"
version=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$app/Contents/Info.plist")
archive="Vellune-$version-universal.zip"
ditto -c -k --keepParent --sequesterRsrc "$app" "$out/$archive"
cd "$out"
shasum -a 256 "$archive" > "$archive.sha256"
shasum -a 256 --check "$archive.sha256"
