#!/usr/bin/env bash
# Prova dell'app su un emulatore Android (in CI), con anteprime.
set -o pipefail
finish() {
  pkill -f 'tail -n +1 -F x.log'
  pkill -f 'adb logcat -v raw'
  true
}
trap finish EXIT
flutter build apk --debug --target-platform android-x64 >build.log 2>&1 || tail -30 build.log
mkdir -p shots
adb shell settings put global hide_error_dialogs 1
# Il launcher dell'emulatore a volte si blocca e copre le schermate.
adb shell pm disable-user --user 0 com.google.android.apps.nexuslauncher >/dev/null 2>&1
: > x.log
adb logcat -c
( { adb logcat -v raw & tail -n +1 -F x.log; } | grep --line-buffered -o 'SHOT:[a-z0-9-]*' \
  | while IFS=: read -r _ n; do
      [ -s "shots/$n.png" ] && continue
      sleep 1; adb exec-out screencap -p </dev/null > "shots/$n.png"
    done ) >/dev/null 2>&1 &
if ! timeout 1200 flutter test integration_test/app_test.dart -d emulator-5554 --reporter expanded 2>&1 | tee x.log; then
  { grep -n -i -E 'TRAD|error|failed|exception|Expected|Actual|\.dart:[0-9]+' x.log | tail -30
    adb logcat -d | grep -i -E 'FATAL|mlkit' | tail -20; } \
    | sed 's/%/%25/g' | awk 'BEGIN{ORS="%0A"} {print}' > err.txt
  echo "::error title=emulator::$(cat err.txt)"
  exit 1
fi
echo "::notice title=emulator::$(grep -m1 -o 'TRAD:.*' x.log)"
