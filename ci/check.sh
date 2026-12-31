#!/bin/bash
set -euo pipefail
bash ci/test.sh
xcodebuild -project OcheDarts.xcodeproj -scheme OcheDarts -configuration Debug -sdk iphonesimulator -destination 'generic/platform=iOS Simulator' -derivedDataPath build/Derived CODE_SIGNING_ALLOWED=NO CODE_SIGN_ENTITLEMENTS="" build | tee build/build.log
app=build/Derived/Build/Products/Debug-iphonesimulator/OcheDarts.app
test -s "$app/Media/sisal.webp"
test -s "$app/Media/pinch.png"
codesign --force --sign - "$app"
id=$(xcrun simctl list devices available -j | python3 -c '
import json, sys, re
devices = json.load(sys.stdin)["devices"]
phones = [(d["name"], tuple(map(int,re.findall("[0-9]+",os.split(".iOS-")[-1]))), d["udid"])
          for os,ds in devices.items() if ".iOS-" in os
          for d in ds if d["name"].startswith("iPhone") and d.get("isAvailable",True)]
if not phones:
    sys.exit("No available iPhone Simulator")
preferred = ["iPhone 16 Pro","iPhone 16","iPhone 17 Pro","iPhone 17","iPhone 15 Pro","iPhone 15","iPhone 16e","iPhone 17 Pro Max","iPhone 16 Pro Max"]
for name in preferred:
    if any(p[0] == name for p in phones):
        phones = [p for p in phones if p[0] == name]
        break
phone = max(phones,key=lambda p:p[1])
print("Selected simulator:", phone, file=sys.stderr)
print(phone[2])')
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
# Reject blank launches, transition overlays and Home frames in place of Match.
# Native macOS image decoding keeps this check independent of third-party packages.
cat > build/verify.swift <<'SWIFT'
import AppKit
import Foundation

let args = CommandLine.arguments
guard let data = try? Data(contentsOf: URL(fileURLWithPath: args[1])),
      let bitmap = NSBitmapImageRep(data: data) else { exit(2) }
let w = bitmap.pixelsWide
let h = bitmap.pixelsHigh
guard h > w && w > 100 else { exit(1) }
var dark = 0, orange = 0, red = 0, green = 0, light = 0
// Bitmap origin may differ between formats. Check controls at either end
// and the scoring rings inside the central section of the portrait frame.
for y in 0..<200 {
    for x in 0..<100 {
        guard let c = bitmap.colorAt(x: x*w/100, y: y*h/200)?.usingColorSpace(.sRGB) else { continue }
        let r = c.redComponent, g = c.greenComponent, b = c.blueComponent
        if max(r,g,b) < 0.39 { dark += 1 }
        if y < 65 || y > 135 {
            if r > 0.8 && g > 0.25 && g < 0.78 && b < 0.42 { orange += 1 }
        }
        if (45...155).contains(y) && (12...88).contains(x) {
            if r > 0.48 && r > 1.7*g && r > 1.5*b { red += 1 }
            if g > 0.28 && g > 1.45*r && g > 1.1*b { green += 1 }
            if r > 0.68 && g > 0.53 && b > 0.35 { light += 1 }
        }
    }
}
print(args[2],w,h,"dark",dark,"orange",orange,"red",red,"green",green,"light",light)
let board = red > 30 && green > 30 && light > 450
let valid = args[2] == "Home" ? orange > 300 : (board && orange < 300)
exit(dark > 5500 && valid ? 0 : 1)
SWIFT
xcrun --sdk macosx swiftc -sdk "$(xcrun --sdk macosx --show-sdk-path)" build/verify.swift -o build/verify
for screen in Home Match Release Flight Impact Landed; do
  pid=$(xcrun simctl launch --terminate-running-process "$id" "$bundle" "-preview${screen}" | awk '{print $NF}')
  [[ "$pid" =~ ^[1-9][0-9]*$ ]] || exit 1
  path="build/$screen.png"
  rm -f "$path"
  hits=0
  for attempt in {1..20}; do
    sleep 3
    kill -0 "$pid"
    capture "$path"
    if build/verify "$path" "$screen"; then
      hits=$((hits+1))
      if [[ "$hits" -ge 2 ]]; then break; fi
    else
      hits=0
    fi
  done
  if [[ "$hits" -lt 2 ]]; then
    echo "Could not verify $screen. Inspect $path and the pixel counts above." >&2
    exit 1
  fi
  kill -0 "$pid"
done
