#!/bin/zsh
# Uses a debug build of the Mac app like a person would, twice, with its own settings, chats and keys, against the
# stand-in AI server. A window opens for about 40 seconds. Nothing leaves this Mac.
# usage: tools/mac_selftest.sh <Mustard.app> [folder for pictures]
APP="$1/Contents/MacOS/Mustard"; PREFS="$HOME/Library/Preferences/com.kiqa.mustard.selftest.plist"
DATA="$(mktemp -d)"; PORTFILE="$DATA/port"
python3 -I "${0:A:h}/fake_provider.py" > "$PORTFILE" & SERVER=$!
for i in {1..50}; do [ -s "$PORTFILE" ] && break; sleep 0.1; done
ARGS=(--provider-url "http://127.0.0.1:$(cat "$PORTFILE")" -ApplePersistenceIgnoreState YES)
# A sandboxed build keeps its test data in its own container and cannot write pictures outside it.
if codesign -d --entitlements - "$1" 2>/dev/null | grep -q app-sandbox; then echo "--- sandboxed build"
else ARGS+=(--data "$DATA/data"); [ -n "$2" ] && { mkdir -p "$2"; ARGS+=(--shots "${2:A}"); }; fi
clean() {
  defaults delete com.kiqa.mustard.selftest >/dev/null 2>&1; rm -f "$PREFS"
  for k in database-key gemini-key omniroute-key nvidia-key recovery-code; do security delete-generic-password -s com.kiqa.mustard.selftest -a $k >/dev/null 2>&1; done
}
clean
# Each half is stopped if it takes too long, so a hang cannot leave a window behind. STDERR=<file> keeps the app's errors.
run() { perl -e 'alarm 120; exec @ARGV' "$APP" --selftest $1 $ARGS 2>>${STDERR:-/dev/null}; }
run 1; A=$?
echo "--- started again"
run 2; B=$?
kill $SERVER 2>/dev/null; clean; rm -rf "$DATA"
exit $((A + B))
