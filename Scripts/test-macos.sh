#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
derived="${DERIVED_DATA:-$PWD/.build-products}"
common=(-project Vellune.xcodeproj -scheme Vellune -destination 'platform=macOS'
  -derivedDataPath "$derived" -skipMacroValidation
  CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= CODE_SIGN_STYLE=Manual)
if [[ "${1:-all}" != test ]]; then
  xcodebuild "${common[@]}" -resolvePackageDependencies
  xcodebuild "${common[@]}" -configuration Debug build-for-testing
fi
if [[ "${1:-all}" != build ]]; then
  swiftc -typecheck Scripts/reset-legacy-history.swift
  swift -DTEST_RESET Scripts/reset-legacy-history.swift
  xcodebuild "${common[@]}" -configuration Debug -parallel-testing-enabled NO \
    -only-testing:VelluneTests test-without-building
fi
