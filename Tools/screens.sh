#!/bin/bash
# Builds the app for the simulator, opens each of the 20 steps and saves a picture of it.
#   Tools/screens.sh OUTPUT_FOLDER
set -uo pipefail
out=$1; mkdir -p "$out"
app=app.pagepile.books
xcodebuild -version | tee "$out/log.txt"
xcodebuild build -project Pagepile.xcodeproj -scheme Pagepile -configuration Debug -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath build ARCHS=arm64 ONLY_ACTIVE_ARCH=NO \
  CODE_SIGNING_ALLOWED=NO -quiet > build.txt 2>&1
built=$?
grep -E "error:|warning:" build.txt | sort -u >> "$out/log.txt"
if [ $built -ne 0 ]; then tail -40 build.txt >> "$out/log.txt"; cat "$out/log.txt"; exit 1; fi

phone=$(xcrun simctl list devices available | grep -E "iPhone 1[67] Pro \(" | tail -1 | grep -oE "[0-9A-F-]{36}")
xcrun simctl boot "$phone"; xcrun simctl bootstatus "$phone" -b > /dev/null
xcrun simctl status_bar "$phone" override --time 9:41 --batteryState charged --batteryLevel 100 --cellularBars 4 --wifiBars 3
xcrun simctl install "$phone" build/Build/Products/Debug-iphonesimulator/Pagepile.app
for step in $(seq 1 20); do
  [ "$step" = 4 ] && xcrun simctl privacy "$phone" grant camera $app
  xcrun simctl launch --terminate-running-process "$phone" $app -demo "$step" >> "$out/log.txt" 2>&1
  sleep $([ "$step" -le 2 ] && echo 6 || echo 3)
  xcrun simctl io "$phone" screenshot --type=jpeg "$out/$(printf %02d "$step").jpg" > /dev/null 2>&1
done
# The real first start, with nothing saved and no sample books.
xcrun simctl launch --terminate-running-process "$phone" $app >> "$out/log.txt" 2>&1; sleep 3
xcrun simctl io "$phone" screenshot --type=jpeg "$out/real-start.jpg" > /dev/null 2>&1
find ~/Library/Logs/DiagnosticReports -name "Pagepile*" -exec cp {} "$out/" \; 2>/dev/null
ls "$out"
