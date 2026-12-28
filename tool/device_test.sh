#!/bin/sh
# CI: runs the device tests of one app on the emulator, against the local stack.
# Usage, from the repository root: sh tool/device_test.sh rider|driver
#
# The emulator sometimes drops off adb during a test ("device offline"). That cuts
# the test off from the app, and the app from the local stack. A drop also clears the
# port set by `adb reverse`, which nothing else does. So all tests run again only if
# that port is gone, at most twice more. If the link held, a failure is final.
# On failure it prints what the device was doing. The app's own messages stay out.
set -eu

app=$1
package="com.fourb.$app.dev"
log="${RUNNER_TEMP:-/tmp}/device.log"
attempts=3

link_held() {
  timeout 10 adb reverse --list 2>/dev/null | grep -q 'tcp:54321'
}

report() {
  echo 'The device now:'
  timeout 10 adb devices || true
  # Android needs a moment to write a crash report.
  sleep 10
  echo "App process: $(timeout 10 adb shell pidof "$package" || echo none)"
  echo '--- The app, and what started or stopped it'
  pids=$(grep -oE "Start proc [0-9]+:$package/" "$log" | grep -oE '[0-9]+' | sort -u | tr '\n' '|')
  grep -E "$package|^[0-9-]+ [0-9:.]+ +(${pids}none) |F DEBUG|F libc|am_crash|am_anr|lowmemorykiller: Kill| adbd " "$log" \
    | grep -vE ' [VDIWEF] flutter *:|PackageWatchdog' | cut -c1-300 | tail -n 400 || true
}

attempt=1
while true; do
  sh tool/wait_for_emulator.sh
  adb logcat -b main,system,crash,events > "$log" 2>&1 &
  recorder=$!
  adb reverse tcp:54321 tcp:54321

  status=0
  (cd "apps/$app" && timeout 600 flutter test integration_test --flavor dev \
    -d emulator-5554 --dart-define-from-file=../../.env.dev.json) || status=$?
  if [ "$status" -eq 0 ]; then
    kill "$recorder" 2>/dev/null || true
    held=yes
    link_held || held=no
    echo "The device tests passed on attempt $attempt. Did the emulator stay connected: $held."
    exit 0
  fi

  held=yes
  link_held || held=no
  echo "Attempt $attempt ended with $status. Did the emulator stay connected: $held."
  report
  kill "$recorder" 2>/dev/null || true
  if [ "$held" = yes ] || [ "$attempt" -ge "$attempts" ]; then
    exit "$status"
  fi
  attempt=$((attempt + 1))
  echo "::warning::The emulator dropped off adb, so all $app device tests run again (attempt $attempt)."
done
