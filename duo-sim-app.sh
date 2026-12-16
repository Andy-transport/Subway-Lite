#!/bin/bash
# iPhone Duo simulator: boot patiently, build simulator app, install, launch, screenshot.
# Runs on Codemagic mac_mini_m2 / Xcode 27.2, branch duo-sim-test only.
# NOTE: bootstatus ending in "Data Migration Failed" is a known Duo runtime
# cosmetic failure; the device still boots. We poll for SpringBoard instead.
set -u
ROOT="$PWD"
ART="$ROOT/duo-artifacts"
mkdir -p "$ART"
SUMMARY="$ART/summary.txt"
: > "$SUMMARY"
log() { echo "[duo] $*"; echo "$*" >> "$SUMMARY"; }

echo "== Xcode =="
ls -d /Applications/Xcode*.app 2>/dev/null
xcodebuild -version

echo "== Pick Duo runtime =="
xcrun simctl list runtimes -j > "$ART/runtimes.json"
RUNTIME=$(python3 - "$ART/runtimes.json" <<'PY'
import json, sys
d = json.load(open(sys.argv[1]))
for r in d.get("runtimes", []):
    types = [t.get("identifier", "") for t in r.get("supportedDeviceTypes", [])]
    if any("iPhone-Duo" in t for t in types) and r.get("isAvailable", True):
        print(r["identifier"]); break
PY
)
if [ -z "$RUNTIME" ]; then log "FAIL no Duo-capable runtime"; exit 2; fi
log "runtime=$RUNTIME"

UDID=$(xcrun simctl create "Duo-QA" com.apple.CoreSimulator.SimDeviceType.iPhone-Duo "$RUNTIME") || {
  log "FAIL simctl create"; exit 3; }
log "udid=$UDID"
xcrun simctl boot "$UDID" 2>&1 | tee "$ART/boot.log" || true

echo "== Wait for SpringBoard (up to 10 min) =="
BOOT_START=$(date +%s)
SPRINGBOARD_AT=""
SHOT=0
while :; do
  NOW=$(date +%s); ELAPSED=$((NOW - BOOT_START))
  if xcrun simctl spawn "$UDID" launchctl list 2>/dev/null | grep -qi springboard; then
    SPRINGBOARD_AT=$ELAPSED
    log "springboard_up_after_sec=$ELAPSED"
    break
  fi
  if [ "$ELAPSED" -ge 600 ]; then
    log "FAIL springboard not up after 600s"
    xcrun simctl io "$UDID" screenshot --display=1 --mask=black "$ART/boot-timeout-outer.png" || true
    exit 4
  fi
  if [ $((ELAPSED / 60)) -gt "$SHOT" ] || [ "$ELAPSED" -lt 5 ]; then
    SHOT=$((ELAPSED / 60 + 1))
    xcrun simctl io "$UDID" screenshot --display=1 --mask=black "$ART/boot-${ELAPSED}s-outer.png" 2>/dev/null || true
    echo "[duo] waiting ${ELAPSED}s, screenshot boot-${ELAPSED}s-outer.png"
  fi
  sleep 15
done
sleep 20
xcrun simctl io "$UDID" enumerate > "$ART/displays.txt" 2>&1 || true
xcrun simctl io "$UDID" screenshot --display=1 --mask=black "$ART/duo-home-outer.png" || true
xcrun simctl io "$UDID" screenshot --display=3 --mask=black "$ART/duo-home-inner.png" || true
log "home_screenshots_taken=1"

echo "== Build simulator app (patched copy, branch build.sh untouched) =="
BUILD_DIR=/tmp/duo-sim-build
rm -rf "$BUILD_DIR"; mkdir -p "$BUILD_DIR"
rsync -a --exclude .git --exclude build --exclude duo-artifacts ./ "$BUILD_DIR/"
cd "$BUILD_DIR"
# Simulator patch: SDK, target triples, Info.plist platform specs.
sed -i '' \
  -e 's/-sdk iphoneos/-sdk iphonesimulator/g' \
  -e 's/--sdk iphoneos/--sdk iphonesimulator/g' \
  -e 's/arm64-apple-ios16\.0/arm64-apple-ios16.0-simulator/g' \
  -e 's/arm64-apple-ios16\.1/arm64-apple-ios16.1-simulator/g' \
  -e 's/"iphoneos", \["iPhoneOS"\]/"iphonesimulator", ["iPhoneSimulator"]/g' \
  -e 's/--platform iphoneos/--platform iphonesimulator/g' \
  build.sh
echo "-- remaining iphoneos refs (comments ok) --"
grep -n "iphoneos" build.sh | head -n 20 || true
if bash build.sh > "$ART/build.log" 2>&1; then
  log "simulator_build=ok"
else
  log "FAIL simulator_build (see build.log tail)"
  tail -n 80 "$ART/build.log"
  exit 5
fi
tail -n 20 "$ART/build.log"

APP="$BUILD_DIR/build/Payload/Subway Tools.app"
if [ ! -d "$APP" ]; then log "FAIL app bundle missing: $APP"; exit 6; fi
# Extensions/Watch are device-oriented and Duo runtime limits extensions;
# main app is the test target. Remove them before signing/install.
rm -rf "$APP/PlugIns" "$APP/Watch"
log "skipped_extensions=PlugIns,Watch (main app only)"
plutil -extract CFBundleIdentifier raw "$APP/Info.plist" | tee -a "$SUMMARY"
plutil -extract CFBundleSupportedPlatforms json "$APP/Info.plist" | tee -a "$SUMMARY" || true
codesign -f -s - --entitlements "$BUILD_DIR/app/SubwayTools.entitlements" "$APP" || {
  log "FAIL codesign app bundle"; exit 7; }
codesign -d --entitlements - "$APP" 2>/dev/null | grep -q "group.com.SubwayLite.Au" \
  && log "entitlements=app-group-ok" || log "WARN entitlements check failed"

echo "== Install + launch =="
xcrun simctl privacy "$UDID" grant all com.SubwayLite.Au 2>/dev/null || true
if xcrun simctl install "$UDID" "$APP" 2>&1 | tee "$ART/install.log"; then
  log "install=ok"
else
  log "FAIL install"; exit 8
fi
xcrun simctl privacy "$UDID" grant all com.SubwayLite.Au || true
LAUNCH_OUT=$(xcrun simctl launch "$UDID" com.SubwayLite.Au 2>&1)
echo "$LAUNCH_OUT" | tee "$ART/launch.log"
log "launch_output=$LAUNCH_OUT"
sleep 20
xcrun simctl spawn "$UDID" launchctl list 2>/dev/null | grep -i -E "subway|SubwayLite" >> "$SUMMARY" || \
  log "WARN app process not found in launchctl list"

echo "== Screenshots (folded posture) =="
xcrun simctl io "$UDID" screenshot --display=1 --mask=black "$ART/duo-app-outer.png" \
  && log "outer_screenshot=ok" || log "FAIL outer screenshot"
xcrun simctl io "$UDID" screenshot --display=3 --mask=black "$ART/duo-app-inner.png" \
  && log "inner_screenshot=ok" || log "FAIL inner screenshot"
sleep 10
xcrun simctl io "$UDID" screenshot --display=1 --mask=black "$ART/duo-app-outer-late.png" || true

echo "== Try hinge open for unfolded inner screen =="
if brew install artemnovichkov/tap/hinge > "$ART/hinge-install.log" 2>&1; then
  if hinge -d "$UDID" open >> "$ART/hinge.log" 2>&1; then
    sleep 8
    xcrun simctl io "$UDID" screenshot --display=3 --mask=black "$ART/duo-app-inner-open.png" \
      && log "hinge_open_inner_screenshot=ok" || log "FAIL hinge open inner screenshot"
    xcrun simctl io "$UDID" screenshot --display=1 --mask=black "$ART/duo-app-outer-open.png" || true
  else
    log "WARN hinge open failed (see hinge.log)"
  fi
else
  log "WARN hinge install failed (see hinge-install.log)"
fi

ls -la "$ART"
cat "$SUMMARY"
log "RESULT done springboard_after_sec=${SPRINGBOARD_AT:-unknown}"
