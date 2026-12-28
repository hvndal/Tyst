#!/usr/bin/env bash
# Every store screen for the given store languages:
#   store_shots.sh <device> <locale>...  -> shots/store-raw/<locale>/<screen>.png
set -u
DEVICE="$1"; shift
xcrun simctl uninstall "$DEVICE" com.hvndal.tyst >/dev/null 2>&1 || true
xcrun simctl install "$DEVICE" "$(find build/Build/Products -maxdepth 2 -name Tyst.app | head -1)"
python3 Tools/store_frames.py --list "$@" | while read -r locale language region screens; do
  mkdir -p "shots/store-raw/$locale"
  for screen in $screens; do
    xcrun simctl launch --terminate-running-process "$DEVICE" com.hvndal.tyst \
      -AppleLanguages "($language)" -AppleLocale "$region" -tystDemo "$screen" </dev/null >/dev/null
    sleep 4
    xcrun simctl io "$DEVICE" screenshot "shots/store-raw/$locale/$screen.png" </dev/null >/dev/null 2>&1
    if ! xcrun simctl spawn "$DEVICE" launchctl list </dev/null 2>/dev/null | grep -q com.hvndal.tyst; then
      python3 Tools/crash.py "crashed on $screen in $language" </dev/null
    fi
  done
done
