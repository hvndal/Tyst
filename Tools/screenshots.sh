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
  sleep 7
  xcrun simctl io "$DEVICE" screenshot "shots/$screen.png" >/dev/null 2>&1
  if ! xcrun simctl spawn "$DEVICE" launchctl list 2>/dev/null | grep -q com.hvndal.tyst; then
    echo "::error title=crashed::the app was not running on $screen"
  fi
done
