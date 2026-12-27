#!/usr/bin/env bash
# Launches the app on one screen at a time and records what it looks like.
set -u
DEVICE="$1"; shift
mkdir -p shots
xcrun simctl boot "$DEVICE" 2>/dev/null || true
xcrun simctl bootstatus "$DEVICE" -b >/dev/null
APP=$(find build/Build/Products -maxdepth 2 -name Tyst.app | head -1)
xcrun simctl status_bar "$DEVICE" override --time 9:41 --batteryLevel 100 >/dev/null 2>&1 || true
for screen in "$@"; do
  xcrun simctl uninstall "$DEVICE" com.hvndal.tyst >/dev/null 2>&1 || true
  xcrun simctl install "$DEVICE" "$APP"
  xcrun simctl launch "$DEVICE" com.hvndal.tyst -tystDemo "$screen" >/dev/null
  sleep 6
  xcrun simctl io "$DEVICE" screenshot "shots/$screen.png" >/dev/null 2>&1
  sips --resampleWidth 430 -s format jpeg -s formatOptions 55 "shots/$screen.png" --out "shots/$screen.jpg" >/dev/null
  if xcrun simctl spawn "$DEVICE" launchctl list 2>/dev/null | grep -q com.hvndal.tyst; then state=running; else state=CRASHED; fi
  echo "::notice title=shot $screen $state::$(base64 -i "shots/$screen.jpg" | tr -d '\n')"
done
