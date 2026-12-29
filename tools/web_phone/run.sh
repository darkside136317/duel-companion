#!/bin/bash
# Tries the web version on the home screen of a simulated iPhone, with
# screenshots. Needs a Mac with Xcode and XcodeGen.
#
#   tools/web_phone/run.sh FOLDER_OF_THE_BUILD [NAME OF THE DEVICE]
#
# Everything it finds out is in /tmp/web_phone.
set -uo pipefail
build=$(cd "$1" && pwd)
wanted=${2:-iPhone 17}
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
xcodegen generate --quiet || exit 1
xcode() {
  xcodebuild "$@" -project WebPhone.xcodeproj -scheme HomeScreenTest \
    -destination "id=$id" -derivedDataPath "$work/build" CODE_SIGNING_ALLOWED=NO
}
xcode build-for-testing >"$work/build.txt" 2>&1 &
building=$!
xcrun simctl bootstatus "$id" -b >/dev/null
xcrun simctl spawn "$id" defaults write com.apple.keyboard.preferences \
  DidShowContinuousPathIntroduction -bool true
# Safari takes minutes to start for the first time.
xcrun simctl openurl "$id" http://localhost:8000/duel-companion/
for _ in $(seq 150); do
  grep -q '"first":' "$work/page.json" 2>/dev/null && break
  sleep 2
done

echo "The iPhone is ready after $SECONDS s"
wait "$building" || { tail -30 "$work/build.txt"; exit 1; }
echo "The test is built after $SECONDS s"
xcode test-without-building -collect-test-diagnostics never >"$work/xcodebuild.txt" 2>&1
status=$?
echo "The test is over after $SECONDS s"
grep -E "error:|failed|passed|Executed" "$work/xcodebuild.txt" | head -40

grep -E '"kind":"(error|rejection|warn)"' "$work/log.txt" | cut -c1-400 | sort -k2 -u | head -40
xcrun simctl shutdown "$id"
exit "$status"
