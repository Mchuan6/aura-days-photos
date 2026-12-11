#!/bin/bash
set -euo pipefail
# CI-only smoke run; tests launchability and produces a native screenshot for review.
SIMULATOR_UDID=$(xcrun simctl list devices available --json | python3 -c '
import json, sys
inventory = json.load(sys.stdin)["devices"]
phones = [d["udid"] for runtime, devices in inventory.items() if ".iOS-" in runtime for d in devices if d.get("isAvailable") and d["name"].startswith("iPhone")]
if not phones:
    sys.exit("No available iPhone simulator runtime")
print(phones[0])
')
xcrun simctl boot "$SIMULATOR_UDID" || true
xcrun simctl bootstatus "$SIMULATOR_UDID" -b
xcrun simctl install "$SIMULATOR_UDID" build-simulator/Build/Products/Debug-iphonesimulator/AuraDaysPhotos.app
mkdir -p screenshots
xcrun simctl launch "$SIMULATOR_UDID" com.chuan.auradays --preview-login
sleep 3
xcrun simctl io "$SIMULATOR_UDID" screenshot screenshots/login.png
xcrun simctl terminate "$SIMULATOR_UDID" com.chuan.auradays
xcrun simctl launch "$SIMULATOR_UDID" com.chuan.auradays --preview-home
sleep 3
xcrun simctl io "$SIMULATOR_UDID" screenshot screenshots/home.png

xcrun simctl terminate "$SIMULATOR_UDID" com.chuan.auradays
xcrun simctl launch "$SIMULATOR_UDID" com.chuan.auradays --preview-detail
sleep 3
xcrun simctl io "$SIMULATOR_UDID" screenshot screenshots/detail.png

xcrun simctl terminate "$SIMULATOR_UDID" com.chuan.auradays
xcrun simctl launch "$SIMULATOR_UDID" com.chuan.auradays --preview-play
sleep 3
xcrun simctl io "$SIMULATOR_UDID" screenshot screenshots/play.png
