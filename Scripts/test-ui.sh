#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
derived="${DERIVED_DATA:-$PWD/.build-products}"
bundle="$derived/UI-$(date +%s).xcresult"
suite=${UI_SUITE:-VelluneUITests/CardPanelUITests}
common=(-project Vellune.xcodeproj -scheme Vellune -destination 'platform=macOS'
  -derivedDataPath "$derived" -skipMacroValidation
  CODE_SIGN_IDENTITY=- DEVELOPMENT_TEAM= CODE_SIGN_STYLE=Manual)
status=0
xcodebuild "${common[@]}" -configuration Debug -parallel-testing-enabled NO \
  -only-testing:"$suite" \
  -resultBundlePath "$bundle" "${1:-test}" || status=$?
if [[ -d "$bundle" && "${CI:-false}" == true &&
      ( "$suite" == VelluneUITests/CardPanelUITests || "$suite" == VelluneUITests/SetupWizardUITests/testFirstLaunchOfPackagedApp ) ]]; then
  xcrun xcresulttool export attachments --path "$bundle" --output-path "$derived/Attachments"
  # Publish only deliberately named test fixtures. Ignore default XCTest
  # failure screenshots and recordings, which may contain unrelated windows.
  python3 - "$derived" <<'PY'
import json, pathlib, re, shutil, sys
root = pathlib.Path(sys.argv[1])
source = root / "Attachments"
dest = root / "Screenshots"
dest.mkdir(exist_ok=True)
for case in json.loads((source / "manifest.json").read_text()):
    for attachment in case["attachments"]:
        match = re.match(r"Vellune-([a-z-]+)", attachment["suggestedHumanReadableName"])
        if not match:
            continue
        filename = attachment["exportedFileName"]
        shutil.copy(source/filename, dest/(match[0]+pathlib.Path(filename).suffix))
print("Exported", [file.name for file in dest.iterdir()])
PY
fi
exit "$status"
