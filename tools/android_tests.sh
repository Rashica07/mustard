#!/bin/zsh
# Runs the Android screen tests on one named device, never on "whatever is connected".
# usage: tools/android_tests.sh <device id, for example emulator-5554> [folder for pictures of the real screens]
[ -n "$1" ] || { echo "Which device? Connected:"; ~/Library/Android/sdk/platform-tools/adb devices; exit 2; }
[ -n "$2" ] && SHOTS="${2:A}"  # before the folder changes
cd "${0:A:h}/../android" && ./gradlew -q :app:assembleDebug :app:assembleDebugAndroidTest || exit 1
adb() { ~/Library/Android/sdk/platform-tools/adb -s "$DEVICE" "$@"; }; DEVICE="$1"
# A device can show as offline for a moment after adb has just started.
for i in {1..60}; do adb shell true >/dev/null 2>&1 && break; sleep 1; done
adb install -r -t app/build/outputs/apk/debug/app-debug.apk && adb install -r -t app/build/outputs/apk/androidTest/debug/app-debug-androidTest.apk || exit 1
# The stand-in AI server on this computer, reached by the phone as its own port 8765.
PORTFILE=$(mktemp); python3 -I ../tools/fake_provider.py > "$PORTFILE" & SERVER=$!
for i in {1..50}; do [ -s "$PORTFILE" ] && break; sleep 0.1; done
adb reverse tcp:8765 tcp:$(cat "$PORTFILE") >/dev/null
OUT=$(adb shell am instrument -w com.kiqa.mustard.dev.test/androidx.test.runner.AndroidJUnitRunner); echo "$OUT"
kill $SERVER; rm -f "$PORTFILE"; adb reverse --remove tcp:8765
if [ -n "$SHOTS" ]; then mkdir -p "$SHOTS"; for f in $(adb shell run-as com.kiqa.mustard.dev ls files/shots 2>/dev/null); do adb exec-out run-as com.kiqa.mustard.dev cat files/shots/$f > "$SHOTS/$f"; done; fi
[[ "$OUT" == *"OK ("* ]]
