#!/bin/bash
# Tries the web version on the home screen of a simulated iPhone, with
# screenshots. Needs a Mac with Xcode and XcodeGen.
#
#   tools/web_phone/run.sh FOLDER_OF_THE_BUILD OUTPUT_FOLDER [NAME OF THE DEVICE]
set -uo pipefail
build=$(cd "$1" && pwd)
mkdir -p "$2"
out=$(cd "$2" && pwd)
wanted=${3:-iPhone 17}
cd "$(dirname "$0")"

work=/tmp/web_phone
rm -rf "$work"
mkdir -p "$work/shots"
python3 serve.py "$build" &
server=$!
trap 'kill $server' EXIT

id=$(xcrun simctl list devices available -j | python3 -c '
import json, re, sys
found = [
    ([int(v) for v in re.findall(r"\d+", system)], d["udid"])
    for system, devices in json.load(sys.stdin)["devices"].items() if "iOS" in system
    for d in devices if d["name"] == sys.argv[1]]
print(max(found)[1])
' "$wanted") || exit 1
defaults write com.apple.iphonesimulator ConnectHardwareKeyboard -bool false
xcrun simctl boot "$id" 2>/dev/null
xcrun simctl bootstatus "$id" -b >/dev/null
xcrun simctl spawn "$id" defaults write com.apple.keyboard.preferences \
  DidShowContinuousPathIntroduction -bool true

xcodegen generate --quiet || exit 1
xcodebuild test -project WebPhone.xcodeproj -scheme HomeScreenTest \
  -destination "id=$id" -derivedDataPath "$work/build" CODE_SIGNING_ALLOWED=NO \
  >"$work/xcodebuild.txt" 2>&1
status=$?
grep -E "error:|failed|passed|Executed" "$work/xcodebuild.txt" | head -40

xcrun simctl openurl "$id" http://localhost:8001/probe.html
sleep 40
xcrun simctl io "$id" screenshot "$work/shots/20-probe.png" >/dev/null 2>&1
cp -R "$work/shots" "$work/log.txt" "$work/xcodebuild.txt" "$out"
grep -E '"kind":"(probe|error|rejection|warn)"' "$work/log.txt" | cut -c1-400 | sort -k2 -u | head -40
xcrun simctl shutdown "$id"
exit "$status"
