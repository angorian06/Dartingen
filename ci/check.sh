#!/bin/bash
set -euo pipefail
bash ci/test.sh
xcodebuild -project OcheDarts.xcodeproj -scheme OcheDarts -configuration Debug -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' -derivedDataPath build/Derived CODE_SIGNING_ALLOWED=NO CODE_SIGN_ENTITLEMENTS="" build | tee build/build.log
app=build/Derived/Build/Products/Debug-iphonesimulator/OcheDarts.app
test -s "$app/Media/board-47.jpg"
codesign --force --sign - "$app"
id=$(xcrun simctl list devices available -j | python3 -c 'import sys,json; print(next(d["udid"] for os,ds in reversed(list(json.load(sys.stdin)["devices"].items())) if ".iOS-" in os for d in ds if d["name"].startswith("iPhone")))')
xcrun simctl bootstatus "$id" -b
xcrun simctl install "$id" "$app"
bundle=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$app/Info.plist")
# Some iPhones expose more than one display. Use the primary ID reported
# by this simulator, retaining the default for single-display runtimes.
display=""
capture() {
  local path="$1" diagnostic
  if [[ -z "$display" ]]; then
    if diagnostic=$(xcrun simctl io "$id" screenshot "$path" 2>&1); then
      return 0
    fi
    display=$(printf '%s\n' "$diagnostic" | sed -nE 's/^[[:space:]]*--display=([0-9]+)[[:space:]].*[(]primary[)].*/\1/p')
    if [[ ! "$display" =~ ^[0-9]+$ ]]; then
      printf '%s\n' "$diagnostic" >&2
      return 1
    fi
    echo "Using primary display $display"
  fi
  xcrun simctl io "$id" screenshot "--display=$display" "$path"
}
for screen in Home Match; do
  pid=$(xcrun simctl launch --terminate-running-process "$id" "$bundle" "-preview${screen}" | awk '{print $NF}')
  sleep 5
  capture "build/$screen.png"
  test -s "build/$screen.png"
  kill -0 "$pid"
done
