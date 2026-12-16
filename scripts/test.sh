#!/usr/bin/env bash
# All of Athena's tests, with BrilliantKit's stand-in for Gemini running.
# Needs BrilliantKit beside this folder and Python 3.10 or newer.
# Usage: scripts/test.sh [simulator id]
set -euo pipefail
cd "$(dirname "$0")/.."
TOOLS="$(pwd)/../BrilliantKit/Tools/halo-emulator"
VENV="${HALO_VENV:-$TOOLS/.venv}"
if [ ! -x "$VENV/bin/pytest" ]; then
    python3 -c 'import sys; sys.exit(sys.version_info < (3, 10))' || { echo "Needs Python 3.10 or newer as python3."; exit 1; }
    python3 -m venv "$VENV"
    "$VENV/bin/pip" install -q -r "$TOOLS/requirements.txt"
fi
SIM="${1:-$(xcrun simctl list devices available | grep -E '^ +iPhone' | tail -1 | grep -oE '[0-9A-F-]{36}')}"

if ! nc -z 127.0.0.1 18770; then
    "$VENV/bin/python" "$TOOLS/fake_gemini.py" 18770 & trap "kill $! 2>/dev/null" EXIT
    sleep 2
fi
xcrun simctl bootstatus "$SIM" -b >/dev/null
ARGS=(-project Athena.xcodeproj -scheme Athena -destination "id=$SIM" ${DERIVED_DATA:+-derivedDataPath "$DERIVED_DATA"})
xcodebuild build-for-testing "${ARGS[@]}" 2>&1 | grep -E "error:|BUILD (SUCCEEDED|FAILED)"
APP="$(xcodebuild -showBuildSettings "${ARGS[@]}" 2>/dev/null | awk -F' = ' '/ BUILT_PRODUCTS_DIR/ && !dir {dir = $2} END {print dir}')/Athena.app"
BUNDLE_ID="$(plutil -extract CFBundleIdentifier raw "$APP/Info.plist")"
xcrun simctl install "$SIM" "$APP"
xcrun simctl privacy "$SIM" grant microphone "$BUNDLE_ID"
xcrun simctl privacy "$SIM" grant location "$BUNDLE_ID"
xcrun simctl location "$SIM" set 41.8827,-87.6233   # Millennium Park, Chicago
TEST_RUNNER_VIRTUAL_HALO=1 xcodebuild test-without-building "${ARGS[@]}" 2>&1 \
    | grep -E "Test Case .*(failed|skipped)|error:|Executed|TEST (EXECUTE )?(SUCCEEDED|FAILED)"
