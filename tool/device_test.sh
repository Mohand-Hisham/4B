#!/bin/sh
# CI: runs the device tests of one app on the emulator, against the local stack.
# Usage, from the repository root: sh tool/device_test.sh rider|driver
# If they fail, it prints what the device was doing. The app's own messages stay out.
set -eu

app=$1
package="com.fourb.$app.dev"
log="${RUNNER_TEMP:-/tmp}/device.log"

sh tool/wait_for_emulator.sh
adb logcat -G 16M || true
(while true; do adb logcat -b main,system,crash,events; sleep 1; done) > "$log" 2>&1 &
recorder=$!

adb reverse tcp:54321 tcp:54321
status=0
(cd "apps/$app" && timeout 900 flutter test integration_test --flavor dev \
  -d emulator-5554 --dart-define-from-file=../../.env.dev.json) || status=$?

if [ "$status" -ne 0 ]; then
  echo "The device tests ended with $status. The device now:"
  adb devices || true
  echo "Ports: $(adb forward --list | tr '\n' ';') $(adb reverse --list | tr '\n' ';')"
  echo "App process: $(adb shell pidof "$package" || echo none)"
  # Android needs a moment to write a crash report.
  sleep 10
  echo "App process after 10 seconds: $(adb shell pidof "$package" || echo none)"
  echo '--- The app, and what started or stopped it'
  pids=$(grep -oE "Start proc [0-9]+:$package/" "$log" | grep -oE '[0-9]+' | sort -u | tr '\n' '|')
  grep -E "$package|^[0-9-]+ [0-9:.]+ +(${pids}none) |F DEBUG|F libc|am_crash|am_anr|lowmemorykiller: Kill| adbd " "$log" \
    | grep -vE ' [VDIWEF] flutter *:|PackageWatchdog' | cut -c1-300 | tail -n 400 || true
fi
kill "$recorder" 2>/dev/null || true
exit "$status"
