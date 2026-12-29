#!/bin/bash
# Runs integration_test/tour_test.dart in a simulator and keeps a screenshot
# wherever it prints "SHOT:name". Needs a Mac with Xcode.
#
#   tools/ios_tour.sh OUTPUT_FOLDER [NAME OF THE DEVICE]
set -uo pipefail
out=$1
wanted=${2:-iPhone 17}
app=dev.duelcompanion.duelCompanion
mkdir -p "$out"

# The newest system that has this device, or one whose name starts like this,
# or else any iPhone.
id=$(xcrun simctl list devices available -j | python3 -c '
import json, re, sys
found = []
for system, devices in json.load(sys.stdin)["devices"].items():
    version = re.search(r"iOS-(\d+)-(\d+)", system)
    for d in devices if version else []:
        name, wanted = d["name"], sys.argv[1]
        rank = (3 if name == wanted else 2 if name.startswith(wanted)
                else name.startswith("iPhone"))
        found.append((rank, [int(v) for v in version.groups()], name, d["udid"]))
best = max(found)
print(best[3])
print("Device: %s, iOS %s" % (best[2], best[1]), file=sys.stderr)
' "$wanted") || exit 1

# Show the keyboard of the phone, not that of the Mac.
defaults write com.apple.iphonesimulator ConnectHardwareKeyboard -bool false
xcrun simctl boot "$id" 2>/dev/null
xcrun simctl bootstatus "$id" -b >/dev/null
# No introduction to swiping over the keys.
xcrun simctl spawn "$id" defaults write com.apple.keyboard.preferences \
  DidShowContinuousPathIntroduction -bool true
xcrun simctl status_bar "$id" override --time 9:41 --batteryState charged --batteryLevel 100

flutter test integration_test/tour_test.dart -d "$id" --reporter expanded 2>&1 |
  while IFS= read -r line; do
    echo "$line"
    if [[ $line =~ SHOT:([a-z0-9-]+) ]]; then
      name=${BASH_REMATCH[1]}
      xcrun simctl io "$id" screenshot "$out/$name.png" </dev/null >/dev/null 2>&1
      if [[ $name == 14-settings ]]; then
        home=$(xcrun simctl get_app_container "$id" "$app" data </dev/null)
        echo "-- stored by the app"
        du -sh "$home/Library/Application Support/"* </dev/null
        xattr -r "$home/Library/Application Support" </dev/null | grep -i backup | head
      fi
    fi
  done
status=${PIPESTATUS[0]}
xcrun simctl shutdown "$id"
exit "$status"
