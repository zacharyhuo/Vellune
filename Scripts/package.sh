#!/bin/bash
# Build an ad-hoc signed Apple silicon preview. No signing certificates are read
# from the login Keychain or added to a CI machine.
set -euo pipefail
cd "$(dirname "$0")/.."
derived="${DERIVED_DATA:-$PWD/.build-products}"
out="${OUTPUT_DIR:-$PWD/dist}"
mkdir -p "$out"
xcodebuild -project Vellune.xcodeproj -scheme Vellune \
  -configuration Release -destination 'generic/platform=macOS' \
  -derivedDataPath "$derived" -skipMacroValidation \
  ONLY_ACTIVE_ARCH=NO ARCHS=arm64 \
  CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= build
app="$derived/Build/Products/Release/Vellune.app"
binary="$app/Contents/MacOS/Vellune"
arch=$(xcrun lipo "$binary" -archs)
[[ "$arch" == "arm64" ]] || { echo "Unexpected architecture $arch" >&2; exit 1; }
minimum=$(/usr/libexec/PlistBuddy -c 'Print LSMinimumSystemVersion' "$app/Contents/Info.plist")
[[ "$minimum" == "27.0" ]] || { echo "Unexpected minimum macOS version $minimum" >&2; exit 1; }
codesign --verify --strict --deep --verbose=2 "$app"
for notice in LICENSE THIRD_PARTY_NOTICES.txt; do
  cmp "$notice" "$app/Contents/Resources/$notice"
done
# Xcode can add debug access to an ad-hoc signature even in Release. Check
# the shipped permissions against the entitlements source.
codesign --display --entitlements - --xml "$app" | \
  python3 -c '
import plistlib, sys
with open("Vellune/Vellune.entitlements", "rb") as source:
    expected = plistlib.load(source)
signed = plistlib.loads(sys.stdin.buffer.read())
if signed.get("com.apple.security.get-task-allow") or not signed.get("com.apple.security.app-sandbox"):
    sys.exit("Refusing a debuggable or unsandboxed Release build")
if signed != expected:
    sys.exit("Unexpected entitlements in the signed executable")
print(sys.argv[1] + " sandbox and distribution entitlements verified")
' "$arch"
version=$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' "$app/Contents/Info.plist")
archive="Vellune-$version-arm64.zip"
ditto -c -k --keepParent --sequesterRsrc "$app" "$out/$archive"
cd "$out"
shasum -a 256 "$archive" > "$archive.sha256"
shasum -a 256 --check "$archive.sha256"
