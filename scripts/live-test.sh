#!/usr/bin/env bash
# A real conversation with the real Gemini service, through a virtual Halo.
# Uses your key and costs a little. Run scripts/test.sh once first.
# Usage: GEMINI_API_KEY=... scripts/live-test.sh [simulator id]
set -euo pipefail
cd "$(dirname "$0")/.."
: "${GEMINI_API_KEY:?Set GEMINI_API_KEY}"
TOOLS="$(pwd)/../BrilliantKit/Tools/halo-emulator"
VENV="${HALO_VENV:-$TOOLS/.venv}"
SIM="${1:-$(xcrun simctl list devices available | grep -E '^ +iPhone' | tail -1 | grep -oE '[0-9A-F-]{36}')}"
SPEECH="$(mktemp -d)"
BRIDGE=
trap 'kill $BRIDGE 2>/dev/null; rm -rf "$SPEECH"' EXIT

record() {
    say -o "$SPEECH/$1.wav" --data-format=LEI16@16000 "$2"
    "$VENV/bin/python" -c 'import sys, wave; open(sys.argv[2], "wb").write(wave.open(sys.argv[1]).readframes(10**9))' "$SPEECH/$1.wav" "$SPEECH/$1.pcm"
}
record question "Hey, I was wondering, what's the capital city of Australia?"
record look "Okay. Can you read this sign for me? Which day are they closed?"
record sum "Quick one. What's seven times eight?"
record weather "What's the weather like in Chicago right now?"
record near "Can you find me a good breakfast spot near me?"
record goodbye "Great, that's everything I needed. I'm done now, goodbye."

"$VENV/bin/python" "$TOOLS/bridge.py" 18765 & BRIDGE=$!
sleep 3
kill -0 $BRIDGE 2>/dev/null || { echo "The virtual Halo did not start. Is port 18765 taken?"; exit 1; }
export TEST_RUNNER_GEMINI_API_KEY="$GEMINI_API_KEY" TEST_RUNNER_SPEECH="$SPEECH"
xcodebuild test -project Athena.xcodeproj -scheme Athena -destination "id=$SIM" -only-testing:AthenaTests/LiveGeminiTests ${REPEAT:+-test-iterations "$REPEAT"} \
    ${DERIVED_DATA:+-derivedDataPath "$DERIVED_DATA"} 2>&1 \
    | grep -E "^LIVE|^\[(VoiceSession|BrilliantManager)\]|Test Case .*(passed|failed|skipped)|error:|TEST (SUCCEEDED|FAILED)"
