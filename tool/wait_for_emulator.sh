#!/bin/sh
# CI: an emulator can drop off adb just after it says it has booted, which cuts
# the link to a test that has already started. Wait until the same connection
# has answered for 30 seconds in a row, for at most 5 minutes.
set -eu

steady=0
last=''
tries=0
while [ "$tries" -lt 150 ]; do
  tries=$((tries + 1))
  # The process changes when the device side of adb restarts.
  now=$(timeout 10 adb shell 'echo "$(getprop sys.boot_completed) $(pidof adbd)"' 2>/dev/null | tr -d '\r') || now=''
  case "$now" in
    '1 '[0-9]*)
      if [ "$now" = "$last" ]; then steady=$((steady + 1)); else steady=0; fi
      ;;
    *) steady=0 ;;
  esac
  last=$now
  if [ "$steady" -ge 15 ]; then
    echo "The emulator is steady after $tries checks."
    exit 0
  fi
  sleep 2
done
echo 'The emulator never became steady.' >&2
exit 1
