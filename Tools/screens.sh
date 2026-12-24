#!/bin/bash
# Builds the app for the simulator, opens each of the 20 steps and saves a picture of it.
#   Tools/screens.sh OUTPUT_FOLDER
set -uo pipefail
out=$1; mkdir -p "$out"
app=app.pagepile.books
xcodebuild -version | tee "$out/log.txt"
xcodebuild build-for-testing -project Pagepile.xcodeproj -scheme Pagepile -configuration Debug -sdk iphonesimulator \
  -destination 'generic/platform=iOS Simulator' -derivedDataPath build ARCHS=arm64 ONLY_ACTIVE_ARCH=NO \
  CODE_SIGNING_ALLOWED=NO -quiet > build.txt 2>&1
built=$?
grep -E "error:|warning:" build.txt | sort -u >> "$out/log.txt"
if [ $built -ne 0 ]; then tail -40 build.txt >> "$out/log.txt"; cat "$out/log.txt"; exit 1; fi

phone=$(xcrun simctl create reader "iPhone 17 Pro" com.apple.CoreSimulator.SimRuntime.iOS-26-2)
xcrun simctl boot "$phone"; xcrun simctl bootstatus "$phone" -b > /dev/null
xcrun simctl status_bar "$phone" override --time 9:41 --batteryState discharging --batteryLevel 100 --cellularBars 4 --wifiBars 3
xcrun simctl install "$phone" build/Build/Products/Debug-iphonesimulator/Pagepile.app
# The keyboard's own welcome message would cover step 2.
xcrun simctl spawn "$phone" defaults write com.apple.keyboard.preferences DidShowContinuousPathIntroduction -bool true
xcrun simctl privacy "$phone" grant camera $app
# Step 3 is the permission question, which stays up until it is answered, so it goes last.
# "real" is the true first start, with nothing saved and no sample books.
for step in 1 2 $(seq 4 20) real 3; do
  [ "$step" = 3 ] && xcrun simctl privacy "$phone" reset camera $app
  xcrun simctl launch --terminate-running-process "$phone" $app $([ "$step" = real ] || echo "-demo $step") >> "$out/log.txt" 2>&1
  case $step in 1|2) sleep 6;; *) sleep 3;; esac
  xcrun simctl io "$phone" screenshot --type=jpeg "$out/$step.jpg" > /dev/null 2>&1
done
# iPhone apps also open on an iPad, so the main screens must hold up there.
pad=$(xcrun simctl create pad "iPad Air 11-inch (M3)" com.apple.CoreSimulator.SimRuntime.iOS-26-2)
xcrun simctl boot "$pad"; xcrun simctl bootstatus "$pad" -b > /dev/null
xcrun simctl install "$pad" build/Build/Products/Debug-iphonesimulator/Pagepile.app
for step in 1 2 9 11 16; do
  xcrun simctl launch --terminate-running-process "$pad" $app -demo $step >> "$out/log.txt" 2>&1; sleep 5
  xcrun simctl io "$pad" screenshot --type=jpeg "$out/ipad-$step.jpg" > /dev/null 2>&1
done
xcrun simctl shutdown "$pad"
# Then use the app like a reader does: add, read, finish, close, reopen, pay.
xcrun simctl terminate "$phone" $app 2>/dev/null
xcodebuild test-without-building -project Pagepile.xcodeproj -scheme Pagepile -derivedDataPath build \
  -destination "id=$phone" -parallel-testing-enabled NO -resultBundlePath walk.xcresult > walk.txt 2>&1
walked=$?
grep -E "error:|Test Case.*(passed|failed)|SUCCEEDED|FAILED" walk.txt | sort -u | tee -a "$out/log.txt"
xcrun xcresulttool export attachments --path walk.xcresult --output-path "$out/walk" > /dev/null 2>&1
find ~/Library/Logs/DiagnosticReports -name "Pagepile*" -exec cp {} "$out/" \; 2>/dev/null
ls "$out"
exit $walked
