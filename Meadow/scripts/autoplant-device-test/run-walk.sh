#!/bin/zsh
# Plays the Queen West walk (1.45 km, ~15 min at 1.6 m/s, a fix every 5 s) on
# a connected iPhone with `xcrun devicectl device simulate location route`,
# then (on `clear`) returns the phone to its real location. No debugger and no Xcode run needed:
# the phone may be locked with Meadow in the background.
#
#   scripts/autoplant-device-test/run-walk.sh <device name|UDID>   walk
#   scripts/autoplant-device-test/run-walk.sh <device> clear       stop early
#   scripts/autoplant-device-test/run-walk.sh <device> pull        copy the
#       Debug diagnostics file out of Meadow's container to ./autoplant-diagnostics.log
#
# Debug builds talk to the real server: every seed planted is real. See
# docs/testing/AUTO-PLANT-DEVICE-TEST.md.
set -euo pipefail
here=${0:A:h}
device=${1:?usage: run-walk.sh <device> [clear|pull]}
action=${2:-walk}
bundle=com.dnadarevic.Meadow

case $action in
  clear)
    xcrun devicectl device simulate location clear --device "$device" ;;
  pull)
    xcrun devicectl device copy from --device "$device" --domain-type appDataContainer \
      --domain-identifier "$bundle" --source Library/Caches/autoplant-diagnostics.log \
      --destination ./autoplant-diagnostics.log
    echo "wrote ./autoplant-diagnostics.log" ;;
  walk)
    # Untested whether `route` blocks for the whole walk or returns once the
    # phone accepted it, so only Ctrl-C clears here; otherwise run `clear`
    # yourself after ~16 min. The phone keeps the last point until cleared.
    trap 'xcrun devicectl device simulate location clear --device "$device" || true; exit 130' INT
    echo "$(date +%T) walking $here/queen-west-walk.json (~15 min; Ctrl-C clears)"
    xcrun devicectl device simulate location route --device "$device" \
      --route-file "$here/queen-west-walk.json"
    echo "$(date +%T) route command returned. When the walk is over: run-walk.sh $device clear" ;;
  *) echo "unknown action $action" >&2; exit 2 ;;
esac
