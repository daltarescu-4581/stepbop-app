#!/bin/zsh
# Generates the project, builds without signing, and runs every test (core, app, UI) on the 390x844 simulator.
set -euo pipefail
cd ${0:A:h:h}
UDID=${STEPBOP_SIM:-9C2C41A8-108A-4D40-8534-A844EE1111C5}
xcodegen generate --quiet
xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl bootstatus "$UDID" -b >/dev/null
rm -rf build/TestResults.xcresult
# Also run the real-notification UI test (hosted CI cannot): TEST_RUNNER_ vars reach the UI test runner.
export TEST_RUNNER_STEPBOP_REAL_NOTIFICATIONS=1
xcodebuild -project Stepbop.xcodeproj -scheme Stepbop -destination "platform=iOS Simulator,id=$UDID" \
  -derivedDataPath build/DerivedData -resultBundlePath build/TestResults.xcresult CODE_SIGNING_ALLOWED=NO test \
  | grep -E "error:|Executed [0-9]+ tests|TEST (SUCCEEDED|FAILED)"
