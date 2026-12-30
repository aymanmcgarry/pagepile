#!/bin/bash
# One set of simulator checks. The sets run side by side on GitHub (.github/workflows/uat.yml).
#   Tools/uat.sh SET OUTPUT_FOLDER
set -uo pipefail
job=$1; out=$2; mkdir -p "$out"
app=app.bookstrata.books
log() { echo "$@" | tee -a "$out/log.txt"; }
fail=0

# The newest book list, when it is not in the app yet.
if [ ! -f Bookstrata/Resources/catalog.sqlite ]; then
  git fetch -q --depth 1 origin catalog && git show FETCH_HEAD:catalog.sqlite > Bookstrata/Resources/catalog.sqlite
fi

build() {
  xcodebuild build-for-testing -project Bookstrata.xcodeproj -scheme Bookstrata -configuration Debug -derivedDataPath build \
    -destination 'generic/platform=iOS Simulator' ARCHS=arm64 ONLY_ACTIVE_ARCH=NO CODE_SIGNING_ALLOWED=NO -quiet > build.txt 2>&1
  local ok=$?
  grep -E "error:|warning:" build.txt | grep -v "not stripping" | sort -u | tee -a "$out/log.txt"
  [ $ok -eq 0 ] || { exit 1; }
}

# The styles that wait for their month must keep working with the newest code. Nothing from this build is tested or sent.
next() {
  cp Next/*.swift Bookstrata/Look/
  if xcodebuild build -project Bookstrata.xcodeproj -scheme Bookstrata -configuration Debug -derivedDataPath next \
    -destination 'generic/platform=iOS Simulator' ARCHS=arm64 ONLY_ACTIVE_ARCH=NO CODE_SIGNING_ALLOWED=NO -quiet > next.txt 2>&1; then log "waiting styles compile"
  else grep "error:" next.txt | sort -u | tee -a "$out/log.txt"; log "FAILED waiting styles"; fail=1; fi
  for file in Next/*.swift; do rm "Bookstrata/Look/$(basename "$file")"; done
}

# start NAME DEVICE_TYPE IOS   sets $phone
start() {
  local runtime
  phone=
  # Newest first. Some runtimes only work with one kind of iPhone, so take the first that accepts this one.
  for runtime in $(xcrun simctl list runtimes available | grep -E "iOS $3" | grep -oE "com\.apple\.CoreSimulator\.SimRuntime\.[A-Za-z0-9-]+" | tail -r | awk '!seen[$0]++'); do
    phone=$(xcrun simctl create "$1" "$2" "$runtime" 2>/dev/null) && break
  done
  [ -n "$phone" ] || { log "FAILED no $2 on iOS $3"; xcrun simctl list runtimes >> "$out/log.txt"; xcrun simctl list devicetypes | grep -E "iPhone|iPad" >> "$out/log.txt"; fail=1; return 1; }
  log "$2, $runtime"
  xcrun simctl boot "$phone"; xcrun simctl bootstatus "$phone" -b > /dev/null
  xcrun simctl status_bar "$phone" override --time 9:41 --batteryState discharging --batteryLevel 100 --cellularBars 4 --wifiBars 3 2>/dev/null
  xcrun simctl spawn "$phone" defaults write com.apple.keyboard.preferences DidShowContinuousPathIntroduction -bool true
  xcrun simctl install "$phone" build/Build/Products/Debug-iphonesimulator/Bookstrata.app
}

# pictures PREFIX STEP...   step 3 is the page before iPhone's camera question, so it needs the answer forgotten and comes last
pictures() {
  local prefix=$1; shift
  xcrun simctl privacy "$phone" grant camera $app
  for step in "$@"; do
    [ "$step" = 3 ] && xcrun simctl privacy "$phone" reset camera $app
    xcrun simctl launch --terminate-running-process "$phone" $app -demo "$step" -picturePrice YES > /dev/null 2>> "$out/log.txt"
    sleep ${wait:-4}
    xcrun simctl io "$phone" screenshot --type=jpeg ${display:-} "$out/$prefix-$step.jpg" > /dev/null 2>> "$out/log.txt"
    [ -s "$out/$prefix-$step.jpg" ] || { log "FAILED no picture $prefix-$step"; fail=1; }
  done
  xcrun simctl terminate "$phone" $app 2> /dev/null
}

# approved SET   compares the pictures with the ones on the branch "approved", which a person has looked at
approved() {
  git fetch -q --depth 1 origin approved 2>/dev/null && mkdir -p looked && git archive FETCH_HEAD "$1" 2>/dev/null | tar x -C looked || { log "no approved pictures for $1"; return; }
  swift Tools/compare.swift "looked/$1" "$out" > compare.txt 2>&1 || fail=1
  tee -a "$out/log.txt" < compare.txt
}

# behind   the pictures BehindTests took, under their own names, compared with the approved ones
behind() {
  python3 - "$out" <<'END'
import json, pathlib, re, subprocess, sys
out = pathlib.Path(sys.argv[1])
for list in out.glob("walk-*/manifest.json"):
    for test in json.loads(list.read_text()):
        for one in test.get("attachments", []):
            if name := re.match(r"(behind .*?)_\d+_", one["suggestedHumanReadableName"]):
                subprocess.run(["sips", "-s", "format", "jpeg", str(list.parent / one["exportedFileName"]), "--out", str(out / (re.sub(r"[^a-z]+", "-", name[1].lower()) + ".jpg"))], stdout=subprocess.DEVNULL)
END
  approved behind
}

# drawn PREFIX   the stack in every monthly style
drawn() {
  for style in $styles; do
    xcrun simctl launch --terminate-running-process "$phone" $app -demo 11 -stackStyle $style > /dev/null 2>> "$out/log.txt"
    sleep 4
    xcrun simctl io "$phone" screenshot --type=jpeg ${display:-} "$out/$1-$style.jpg" > /dev/null 2>&1
  done
}

# The folding iPhone has two built-in screens. Without being told which, simctl photographs neither.
duo() {
  start duo "iPhone Duo" 27 && {
    # The open one is black until the phone is unfolded, and simctl can't unfold it. The last one listed is the cover screen.
    local screen
    xcrun simctl io "$phone" enumerate > duo.txt 2>&1
    screen=$(awk '/UUID:/ {id=$2} /Display class: 0/ {print id}' duo.txt | tail -1)
    # It is slower to start an app than the others.
    display="--display=$screen" wait=9
    pictures duo 1 2 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 22 23 26
    drawn duo
    display= wait=
    walk PictureTests WalkthroughTests/testFirstBookFromTypingToTheStack; }
}

# walk TEST...
# When the app stands still while it works hard, this writes down what it is doing.
watch() {
  local number=0 pid
  while sleep 15; do
    pid=$(pgrep -f "Bookstrata.app/Bookstrata" | head -1)
    [ -n "$pid" ] && [ "$(ps -o %cpu= -p "$pid" | cut -d. -f1 | tr -d ' ')" -gt 85 ] 2>/dev/null && [ $number -lt 12 ] && {
      number=$((number + 1)); sample "$pid" 2 -file "$out/busy-$number.txt" > /dev/null 2>&1; }
  done
}

walk() {
  local only=() result="walk-$RANDOM.xcresult"
  for test in "$@"; do only+=("-only-testing:BookstrataUITests/$test"); done
  xcodebuild test-without-building -project Bookstrata.xcodeproj -scheme Bookstrata -derivedDataPath build -destination "id=$phone" \
    -parallel-testing-enabled NO -resultBundlePath "$result" "${only[@]}" > walk.txt 2>&1 || fail=1
  grep -E "error:|Test Case.*(passed|failed|skipped)|SUCCEEDED|FAILED|^AUDIT|^NOTE|^FIRST USE|^STORE" walk.txt | sort -u | tee -a "$out/log.txt"
  grep -q "Test Case" walk.txt || { log "FAILED no test ran"; tail -40 walk.txt | cut -c1-400 >> "$out/log.txt"; fail=1; }
  cp "$(xcrun simctl get_app_container "$phone" $app data)/Library/Caches/plan.txt" "$out/plan-${result%.xcresult}.txt" 2>/dev/null
  rm -rf all
  xcrun xcresulttool export attachments --path "$result" --output-path all > /dev/null 2>&1
  mkdir -p "$out/${result%.xcresult}"; find all \( -name "*.png" -o -name "*.jpg" -o -name "*.jpeg" -o -name "*.heic" -o -name "*.txt" -o -name manifest.json \) -size -5M -exec cp {} "$out/${result%.xcresult}/" \; 2>/dev/null
}

every="1 2 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 4 3"
styles="loosePile bookshelf"
xcodebuild -version | tee "$out/log.txt"
log "code: $(git rev-parse --short HEAD)"
log "iOS here: $(xcrun simctl list runtimes available | grep -oE "^iOS [0-9.]+" | tr "\n" " ")"
# One build with every break in it, all switched off.
if [ "$job" = breaks ]; then python3 Tools/break_screens.py put || exit 1; fi
if [ "$job" = screens ]; then python3 Tools/every_if.py list > "$out/breaks.txt" && mkdir -p clean && cp -R Tools Bookstrata clean/ && python3 Tools/every_if.py put || exit 1; fi
build
case $job in
  build) log "it compiles" ;;
  # Only what failed last time. The list changes with every run.
  failed)
    # The failed payment comes first, because the tests after it are the ones that lost a tap.
    start reader "iPhone 17" 26.2 && walk MoneyTests/testAPaymentThatFailsIsExplainedAndNothingIsLost MoneyTests/testAPlanThatRanOutKeepsEveryBook MoneyTests/testARefundLocksAgainAndKeepsEveryBook MoneyTests/testARenewalKeepsThePlanOn DetailTests/testAFormStartsEmptyAfterABookWasAdded DetailTests/testASavedCopyBringsTheBooksBack DetailTests/testThePlanCanBeManagedWhenApplesPageStaysAway
    xcrun simctl shutdown all
    start older "iPhone 16" 18.6 && walk DetailTests/testASavedCopyBringsTheBooksBack DetailTests/testAListIsReadFromAFile ;;
  # The same for iOS 27, which needs the newer Mac.
  failed27)
    start reader27 "iPhone 17" 27 && walk MoneyTests WalkthroughTests/testGoalCanBeChanged WalkthroughTests/testAFarPageCanBeTyped WalkthroughTests/testTheSamePlaceIsFoundInEveryCopyAndBack DetailTests/testDatesCanBeChanged ;;
  current) start reader "iPhone 17" 26.2 && { pictures normal $every; drawn normal; approved current; walk WalkthroughTests ReadingTests MoneyTests PageEndTests FreeTests DetailTests BehindTests; behind; } ;;
  # Only the newest tests.
  more) start reader "iPhone 17" 26.2 && { walk FreeTests DetailTests BehindTests ${MORE-MoneyTests/testAddingAFinishedBookIsAResultAndABookForLaterIsNot WalkthroughTests/testSearchFindsAWellKnownBook WalkthroughTests/testAFarPageCanBeTyped WalkthroughTests/testTheSamePlaceIsFoundInEveryCopyAndBack WalkthroughTests/testTheTwoTabs WalkthroughTests/testBooksFoundAtTheLargestLetters WalkthroughTests/testEveryDetailOfABookIsKeptAfterTheAppCloses ReadingTests/testWhatAMonthSays ReadingTests/testSearchingMyBooks}; behind; } ;;
  small)
    start small "iPhone SE (3rd generation)" 26.2 && {
      pictures small $every
      drawn small
      xcrun simctl ui "$phone" content_size accessibility-extra-extra-extra-large
      pictures small-hugetext 1 2 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20 22 23 25 26
      drawn small-hugetext
      approved small
      xcrun simctl ui "$phone" content_size large
      walk AccessibilityTests PageEndTests; } ;;
  older) start older "iPhone 16" 18.6 && { pictures older 1 8 9 11 13 16 22 23; drawn older; walk WalkthroughTests ReadingTests FreeTests DetailTests; } ;;
  # Proves that a test notices each break in Tools/break_screens.py. BREAKS="3 7" tries only those, and an empty one tries them all.
  breaks)
    # Only what was missed last time. The list changes with every run.
    BREAKS=${BREAKS-48 49 50}
    start reader "iPhone 17" 26.2 && {
      python3 Tools/break_screens.py list > breaks.txt
      while IFS=$'\t' read -r number test line <&3; do
        [ -n "${BREAKS:-}" ] && ! grep -qw "$number" <<< "$BREAKS" && continue
        TEST_RUNNER_BREAK=$number xcodebuild test-without-building -project Bookstrata.xcodeproj -scheme Bookstrata -derivedDataPath build -destination "id=$phone" \
          -parallel-testing-enabled NO "-only-testing:BookstrataUITests/$test" > one.txt 2>&1
        if grep -q "Test Case.*failed" one.txt; then log "caught $number: $(grep -m1 -oE "(error: -.*|^AUDIT.*)" one.txt | sed 's/.*\] : //' | cut -c1-160)"
        elif grep -q "Test Case.*passed" one.txt; then log "NOT NOTICED $number by $test: $line"; fail=1
        else log "FAILED no test ran for $number"; tail -5 one.txt >> "$out/log.txt"; fail=1; fi
      done 3< breaks.txt; } ;;
  # Breaks every condition and every step in the screens (Tools/every_if.py). It stops after a while, and the next run goes on from there.
  screens)
    git fetch -q --depth 1 origin results-screens 2>/dev/null && git archive FETCH_HEAD answers.txt visited breaks.txt 2>/dev/null | { mkdir -p before; tar x -C before; }
    start reader "iPhone 17" 26.2 && {
      if python3 clean/Tools/every_if.py go_on before "$out"; then log "going on from $(wc -l < "$out/answers.txt") answers"
      else
        # First with no break: which test comes past what. A test that fails now proves nothing later.
        walk WalkthroughTests ReadingTests MoneyTests FreeTests DetailTests
        cp -R "$(xcrun simctl get_app_container "$phone" $app data)/Library/Caches/visited" "$out/"
        for test in $(grep "Test Case.*failed" walk.txt | grep -oE "test[A-Za-z]+\]" | tr -d "]"); do rm -f "$out/visited/$test.txt"; done
      fi
      fail=0
      while [ $SECONDS -lt ${LONGEST:-9000} ]; do
        read -r number tests <<< "$(python3 clean/Tools/every_if.py next "$out")"
        [ -n "$number" ] || { log "every break was tried"; break; }
        answer=missed
        for test in $tests; do
          class=$(basename "$(grep -l "func $test()" BookstrataUITests/*.swift | head -1)" .swift)
          TEST_RUNNER_BREAK=$number xcodebuild test-without-building -project Bookstrata.xcodeproj -scheme Bookstrata -derivedDataPath build -destination "id=$phone" \
            -parallel-testing-enabled NO "-only-testing:BookstrataUITests/$class/$test" > one.txt 2>&1
          if grep -q "Test Case.*failed" one.txt; then answer=caught; break; fi
        done
        python3 clean/Tools/every_if.py answer "$out" "$number" $answer
      done
      log "caught $(grep -c "^caught" "$out/answers.txt"), missed $(grep -c "^missed" "$out/answers.txt") of $(wc -l < "$out/breaks.txt")"; } ;;
  plan)
    # Every purchase check on the oldest iOS.
    start older "iPhone 16" 18.6 && {
      watch & watcher=$!
      # Apple's test App Store gives no answer in the first minutes on this old simulator, so what failed gets a second try.
      before=$fail
      walk MoneyTests
      again=$(grep -oE "MoneyTests test[A-Za-z]+\]' failed" walk.txt | grep -oE "test[A-Za-z]+" | sort -u | sed 's|^|MoneyTests/|')
      if [ -n "$again" ]; then log "second try: $again"; fail=$before; walk $again; fi
      kill $watcher
      xcrun simctl spawn "$phone" log show --last 50m --style compact --predicate 'process == "storekitd" OR (process == "Bookstrata" AND subsystem CONTAINS "storekit")' 2>/dev/null | cut -c1-300 | tail -6000 > "$out/appstore.txt"; }
    xcrun simctl shutdown all
    start small "iPhone SE (3rd generation)" 26.2 && walk PageEndTests ;;
  newest)
    start reader27 "iPhone 17" 27 && walk WalkthroughTests ReadingTests MoneyTests FreeTests DetailTests ;;
  wide)
    start big "iPhone 18 Pro Max" 27 && { wait=9; pictures big $every; drawn big; wait=; }
    xcrun simctl shutdown all
    start pad "iPad (A16)" 27 && { pictures ipad 1 2 9 11 16 20; walk WalkthroughTests/testFirstBookFromTypingToTheStack; }
    xcrun simctl shutdown all
    duo ;;
  languages)
    # Apple's own list of every sentence in the app, to catch one that Tools/words.py misses or reads wrong.
    xcodebuild -exportLocalizations -project Bookstrata.xcodeproj -localizationPath exported -exportLanguage es > export.txt 2>&1 || { tail -20 export.txt >> "$out/log.txt"; fail=1; }
    python3 - exported/es.xcloc/Localized\ Contents/es.xliff <<'END' | tee -a "$out/log.txt"
import re, sys, xml.etree.ElementTree as tree
space = "{urn:oasis:names:tc:xliff:document:1.2}"
for file in tree.parse(sys.argv[1]).iter(space + "file"):
    for unit in file.iter(space + "trans-unit"):
        words = unit.find(space + "source").text or ""
        if unit.find(space + "target") is None and re.search(r"[^\W\d_]", re.sub(r"%(\d\$)?(@|lld)|Bookstrata", "", words)):
            print("NOT TRANSLATED", file.get("original"), repr(words))
END
    start words "iPhone SE (3rd generation)" 26.2 && for language in "es MX" "pt-BR BR" "ja JP" "de DE" "fr FR" "es-ES ES" "it IT" "ko KR" "zh-Hant TW"; do
      set -- $language
      xcrun simctl spawn "$phone" defaults write -g AppleLanguages -array "$1"
      xcrun simctl spawn "$phone" defaults write -g AppleLocale -string "${1%-*}_$2"
      xcrun simctl shutdown "$phone"; xcrun simctl boot "$phone"; xcrun simctl bootstatus "$phone" -b > /dev/null
      pictures "$1" $every
    done ;;
  arabic)
    # Every screen from right to left. Saudi Arabia writes ٠١٢٣ and may use the Islamic calendar, the UAE writes 0123.
    speak() {
      xcrun simctl spawn "$phone" defaults write -g AppleLanguages -array ar
      xcrun simctl spawn "$phone" defaults write -g AppleLocale -string "$1"
      xcrun simctl shutdown "$phone"; xcrun simctl boot "$phone"; xcrun simctl bootstatus "$phone" -b > /dev/null
    }
    start arabic "iPhone 17" 26.2 && { speak ar_SA; pictures ar $every; drawn ar; walk ArabicTests; speak ar_AE; pictures ar-AE 1 9 11 13 16 20 26; }
    xcrun simctl shutdown all
    start arabicsmall "iPhone SE (3rd generation)" 26.2 && {
      speak "ar_SA@calendar=islamic-umalqura"; pictures ar-small $every; drawn ar-small
      xcrun simctl ui "$phone" content_size accessibility-extra-extra-extra-large
      pictures ar-hugetext 1 2 7 8 9 10 11 12 13 15 16 20 23 26; } ;;
  store)
    # The screens behind the App Store pictures, in the order they are shown, then the price page for the plan's own review picture.
    # The scanner shows no book here, because a simulated iPhone has no camera. That one comes from a real iPhone.
    start store "iPhone 17 Pro Max" 26.2 && for language in "en US" "es MX" "pt-BR BR" "ja JP" "de DE" "fr FR" "es-ES ES" "it IT" "ko KR" "zh-Hant TW" "ar SA"; do
      set -- $language
      mkdir -p "$out/$1"; number=0
      xcrun simctl privacy "$phone" grant camera $app
      for step in 26 9 11 29 4 13 24 16; do
        number=$((number + 1))
        xcrun simctl launch --terminate-running-process "$phone" $app -demo $step -picturePrice YES -AppleLanguages "($1)" -AppleLocale "${1%-*}_$2" > /dev/null 2>> "$out/log.txt"
        sleep 4
        xcrun simctl io "$phone" screenshot --type=png "$out/$1/$number.png" > /dev/null 2>&1
      done
    done ;;
  random)
    # The app people download must hold no sample data and no shortcuts.
    xcodebuild build -project Bookstrata.xcodeproj -scheme Bookstrata -configuration Release -derivedDataPath release \
      -destination 'generic/platform=iOS' CODE_SIGNING_ALLOWED=NO -quiet > release.txt 2>&1 || { tail -30 release.txt >> "$out/log.txt"; fail=1; }
    real=release/Build/Products/Release-iphoneos/Bookstrata.app
    for word in Middlemarch planPage picturePrice startOver noSpace "Page edges" "Cover wall" "Big type" Midnight "Book number"; do
      if strings - "$real/Bookstrata" | grep -q "$word"; then log "FAILED release build contains $word"; fail=1; else log "release build is free of: $word"; fi
    done
    # The other languages stay out of the released app until the owner turns them on.
    if [ -n "$(find "$real" -maxdepth 1 -name "*.lproj" ! -name "en.lproj" ! -name "Base.lproj")" ]; then log "FAILED release build contains another language"; fail=1; else log "release build is English only"; fi
    if [ -n "$(find "$real" -name "Arabic-*")" ]; then log "FAILED release build contains the Arabic letters"; fail=1; else log "release build has no Arabic letters"; fi
    strings - "$real/Bookstrata" | grep -oE "(https?://|mailto:)[^ ]+" | sort -u | sed 's/^/address in the app: /' | tee -a "$out/log.txt"
    log "release size: $(du -sm "$real" | cut -f1) MB"
    start random "iPhone 17" 26.2 && {
      ( while sleep 60; do ps axo rss,comm | awk '/Bookstrata.app\/Bookstrata$/ {print "memory MB:", int($1/1024)}'; done >> "$out/memory.txt" ) &
      watch=$!
      walk RandomTapTests; kill $watch; }
    next ;;
esac
find ~/Library/Logs/DiagnosticReports -name "Bookstrata*" -exec cp {} "$out/" \; 2>/dev/null
log "finished $job, problems: $fail"
exit $fail
