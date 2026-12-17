#!/bin/bash
# iPhone Duo simulator full test (26B14 code on duo-sim-test branch).
# Runs on Codemagic mac_mini_m2 / Xcode 27.2, branch duo-sim-test only.
# Fixes vs B10 run (Codemagic Duo build #2, c1e058a):
#  1. Boot false-positive: launchctl grep springboard hit at t=0 while
#     the screen was still the Apple-logo boot image. Now: boot starts,
#     the simulator build runs while it boots (>=3 min before any
#     judgement), then we poll screenshots and only proceed when the
#     outer screen is no longer the (near-black) boot image AND
#     SpringBoard PID is stable across two checks 30s apart.
#  2. App Intents metadata: processor failed with
#     'Unable to find matching source file for path "app/AppIntents.swift"'
#     when the build copy lived under /tmp (symlink to /private/tmp,
#     recorded relative paths no longer match the absolute source list),
#     then build.sh strict verification exited. Now: build copy lives
#     inside the clone (no /tmp), AND in the simulator copy only, the
#     App Intents metadata strict checks are downgraded to warnings
#     (simulator test does not need Siri registration). The branch
#     build.sh itself is untouched.
set -u
set -o pipefail
ROOT="$PWD"
ART="$ROOT/duo-artifacts"
mkdir -p "$ART"
SUMMARY="$ART/summary.txt"
: > "$SUMMARY"
log() { echo "[duo] $*"; echo "$*" >> "$SUMMARY"; }
APP_ID="com.SubwayLite.Au"

shot() { # shot <name> : outer+inner screenshots
  xcrun simctl io "$UDID" screenshot --display=1 --mask=black "$ART/$1-outer.png" 2>/dev/null \
    && log "shot $1 outer ok" || log "WARN shot $1 outer failed"
  xcrun simctl io "$UDID" screenshot --display=3 --mask=black "$ART/$1-inner.png" 2>/dev/null \
    && log "shot $1 inner ok" || log "WARN shot $1 inner failed"
}

# is_boot_or_black <png> : exit 0 if image is near-black (boot logo /
# black screen): sampled dark-pixel fraction > 0.90 and mean < 25.
is_boot_or_black() {
  local bmp="$ART/.probe.bmp"
  sips -s format bmp "$1" --out "$bmp" >/dev/null 2>&1 || return 1
  python3 - "$bmp" <<'PY'
import struct, sys
d = open(sys.argv[1], 'rb').read()
off = struct.unpack_from('<I', d, 10)[0]
w, h = struct.unpack_from('<ii', d, 18)
bpp = struct.unpack_from('<H', d, 28)[0] // 8
if bpp < 3 or w == 0 or h == 0:
    sys.exit(1)
h = abs(h)
row = ((w * bpp + 3) // 4) * 4
dark = total = ssum = 0
for y in range(0, h, 8):
    base = off + y * row
    for x in range(0, w, 8):
        p = base + x * bpp
        if p + 2 >= len(d):
            continue
        b, g, r = d[p], d[p+1], d[p+2]
        total += 1
        ssum += r + g + b
        if r + g + b < 60:
            dark += 1
if total == 0:
    sys.exit(1)
darkfrac = dark / total
mean = ssum / total / 3
print("darkfrac=%.3f mean=%.1f" % (darkfrac, mean))
sys.exit(0 if (darkfrac > 0.90 and mean < 25) else 1)
PY
}

echo "== Xcode =="
ls -d /Applications/Xcode*.app 2>/dev/null
xcodebuild -version
git log -1 --oneline >> "$SUMMARY" 2>/dev/null || true
log "branch_head=$(git rev-parse --short HEAD 2>/dev/null || echo unknown)"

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
BOOT_START=$(date +%s)
xcrun simctl boot "$UDID" 2>&1 | tee "$ART/boot.log" || true
log "boot_started_at_elapsed=0 (build runs while booting; no judgement before 180s)"

echo "== Build simulator app (patched copy inside clone, branch build.sh untouched) =="
BUILD_DIR="$ROOT/duo-sim-build-copy"
rm -rf "$BUILD_DIR"; mkdir -p "$BUILD_DIR"
rsync -a --exclude .git --exclude build --exclude duo-artifacts \
  --exclude duo-sim-build-copy ./ "$BUILD_DIR/"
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
# Simulator-only patch: App Intents metadata strict verification ->
# non-fatal warnings (Siri registration not needed for Duo UI test).
python3 - <<'PY'
import re
src = open('build.sh').read()
subs = [
  # main app metadata missing -> warn, continue
  (r'(ERROR: App Intents metadata missing at canonical path[^\n]*\n)\s*exit 1',
   r'\1  echo "WARN(simulator): App Intents metadata missing; continuing (Siri not tested in simulator)"'),
  # widget appex metadata missing -> warn, continue
  (r'(ERROR: widget App Intents metadata missing at canonical path[^\n]*\n)\s*exit 1',
   r'\1  echo "WARN(simulator): widget App Intents metadata missing; continuing"'),
]
for pat, rep in subs:
    src, n = re.subn(pat, rep, src)
    print("simulator patch applied x%d: %s" % (n, pat[:60]))
# Inline strict checks on the metadata files (per-intent grep,
# autoShortcuts library, widget intent): downgrade exit 1 to true
# on those lines only.
lines = src.split("\n")
patched = 0
for i, line in enumerate(lines):
    if "exit 1" in line and ("extract.actionsdata" in line or "autoShortcuts" in line):
        lines[i] = line.replace("exit 1", "true")
        patched += 1
print("simulator inline metadata checks downgraded x%d" % patched)
open('build.sh', 'w').write("\n".join(lines))
PY
echo "-- remaining iphoneos refs (comments ok) --"
grep -n "iphoneos" build.sh | head -n 20 || true
if bash build.sh > "$ART/build.log" 2>&1; then
  log "simulator_build=ok"
else
  log "FAIL simulator_build (see build.log tail)"
  tail -n 80 "$ART/build.log"
  # still record boot state for diagnosis
  shot boot-on-build-fail
  exit 5
fi
tail -n 20 "$ART/build.log"
cd "$ROOT"

echo "== Wait for home screen (screenshot-judged, min 180s after boot) =="
HOME_AT=""
SB_PID_PREV=""
while :; do
  NOW=$(date +%s); ELAPSED=$((NOW - BOOT_START))
  if [ "$ELAPSED" -lt 180 ]; then sleep 15; continue; fi
  xcrun simctl io "$UDID" screenshot --display=1 --mask=black "$ART/boot-poll-outer.png" 2>/dev/null || true
  STATS=$(is_boot_or_black "$ART/boot-poll-outer.png" 2>/dev/null)
  IS_BOOT=$?
  SB_PID=$(xcrun simctl spawn "$UDID" launchctl list 2>/dev/null | grep -i springboard | awk '{print $1}' | head -1)
  log "boot_poll elapsed=${ELAPSED}s $STATS springboard_pid=${SB_PID:-none}"
  if [ "$IS_BOOT" -ne 0 ] && [ -n "$SB_PID" ] && [ "$SB_PID" = "$SB_PID_PREV" ]; then
    HOME_AT=$ELAPSED
    log "home_screen_confirmed_after_sec=$ELAPSED (screenshot not boot image, SpringBoard PID stable)"
    break
  fi
  # iter4: build #6 boot flaked (SpringBoard never came up, screenshot
  # failed). Re-issue boot once mid-wait; harmless if already booting.
  if [ "$ELAPSED" -ge 600 ] && [ -z "$SB_PID" ] && [ -z "${REBOOTED:-}" ]; then
    REBOOTED=1; log "re-issuing simctl boot at ${ELAPSED}s (SpringBoard still none)"
    xcrun simctl boot "$UDID" >> "$ART/boot.log" 2>&1 || true
  fi
  SB_PID_PREV="$SB_PID"
  if [ "$ELAPSED" -ge 1800 ]; then
    log "FAIL home screen not reached after 1800s (still boot/black or SpringBoard unstable)"
    shot boot-timeout
    xcrun simctl list devices booted >> "$SUMMARY" 2>&1 || true
    exit 4
  fi
  sleep 30
done
xcrun simctl io "$UDID" enumerate > "$ART/displays.txt" 2>&1 || true
shot duo-home

APP="$BUILD_DIR/build/Payload/Subway Tools.app"
if [ ! -d "$APP" ]; then log "FAIL app bundle missing: $APP"; exit 6; fi
# Extensions/Watch are device-oriented and Duo runtime limits extensions;
# main app is the test target. Remove them before signing/install.
rm -rf "$APP/PlugIns" "$APP/Watch"
log "skipped_extensions=PlugIns,Watch (main app only)"
# Iteration 2 fix: build #4 install failed "Missing bundle ID" while
# CFBundleIdentifier was present; CFBundleSupportedPlatforms likely
# still ['iPhoneOS'] (sed pattern did not match the generated plist),
# which simulator installd rejects. Force simulator platform keys
# on the built bundle and log them before install.
# NOTE iter2 bug: 'plutil -replace ... -json' truncated Info.plist to
# 19 bytes. Use python plistlib instead and verify afterwards.
python3 - "$APP/Info.plist" <<'PYEOF'
import plistlib, sys
path = sys.argv[1]
d = plistlib.load(open(path, 'rb'))
d['CFBundleSupportedPlatforms'] = ['iPhoneSimulator']
d['DTPlatformName'] = 'iphonesimulator'
plistlib.dump(d, open(path, 'wb'))
d2 = plistlib.load(open(path, 'rb'))
assert d2['CFBundleIdentifier'] == 'com.SubwayLite.Au', d2.get('CFBundleIdentifier')
assert d2['CFBundleSupportedPlatforms'] == ['iPhoneSimulator']
print('plist patched ok:', d2['CFBundleIdentifier'], d2['CFBundleSupportedPlatforms'])
PYEOF
ls -l "$APP/Info.plist" | tee -a "$SUMMARY"
plutil -extract CFBundleIdentifier raw "$APP/Info.plist" | tee -a "$SUMMARY"
plutil -extract CFBundleExecutable raw "$APP/Info.plist" | tee -a "$SUMMARY"
plutil -extract CFBundleSupportedPlatforms json "$APP/Info.plist" | tee -a "$SUMMARY" || true
ls -la "$APP" >> "$SUMMARY"
codesign -f -s - --entitlements "$BUILD_DIR/app/SubwayTools.entitlements" "$APP" || {
  log "FAIL codesign app bundle"; exit 7; }

echo "== Install + first launch (welcome / privacy) =="
xcrun simctl privacy "$UDID" grant all "$APP_ID" 2>/dev/null || true
if xcrun simctl install "$UDID" "$APP" 2>&1 | tee "$ART/install.log"; then
  log "install=ok"
else
  log "FAIL install"; exit 8
fi
xcrun simctl privacy "$UDID" grant all "$APP_ID" || true
if ! xcrun simctl launch "$UDID" "$APP_ID" 2>&1 | tee "$ART/launch.log"; then
  log "FAIL launch (see launch.log); aborting page matrix"
  shot launch-failed
  exit 9
fi
sleep 8;  shot first-launch-8s
sleep 17; shot first-launch-25s

echo "== Seed consent (test setup only) + relaunch =="
# Privacy consent version as in B14 PrivacyGate.policyVersion; seeding
# it is test setup so deep-link pages are not blocked by the consent
# card (the card itself is captured above).
xcrun simctl terminate "$UDID" "$APP_ID" 2>/dev/null || true
xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-privacyPolicyVersion "2026-12-08" \
  && log "seeded_privacy_consent=2026-12-08" || log "WARN seeding consent failed"
xcrun simctl launch "$UDID" "$APP_ID" 2>&1 | tee -a "$ART/launch.log"
sleep 15; shot main-home
xcrun simctl spawn "$UDID" launchctl list 2>/dev/null | grep -i -E "subway|SubwayLite" >> "$SUMMARY" \
  || log "WARN app process not found in launchctl list"

deeplink() { # deeplink <name> <url> <wait-sec>
  log "deeplink $1 $2"
  xcrun simctl openurl "$UDID" "$2" >> "$ART/openurl.log" 2>&1 || log "WARN openurl $1 failed"
  sleep "${3:-6}"
  shot "$1"
}
urlenc() { python3 -c "import sys,urllib.parse;print(urllib.parse.quote(sys.argv[1]))" "$1"; }

echo "== Page matrix via deep links (closed posture, light, zh-Hans) =="
xcrun simctl ui "$UDID" appearance light || true
deeplink page-route-beijing "subwaymotion://route?from=$(urlenc 西直门)&to=$(urlenc 国贸)" 8
deeplink page-search-station "subwaymotion://search?station=$(urlenc 西直门)" 8
deeplink page-line-map "subwaymotion://line-map" 8
deeplink page-timetable-line1 "subwaymotion://timetable?line=$(urlenc 1号线)" 8
deeplink page-first-train "subwaymotion://first-train?station=$(urlenc 西直门)" 8
deeplink page-route-shanghai "subwaymotion://route?city=sh&from=$(urlenc 人民广场)&to=$(urlenc 陆家嘴)" 8
deeplink page-route-guangzhou "subwaymotion://route?city=gz&from=$(urlenc 广州南站)&to=$(urlenc 珠江新城)" 8
deeplink page-open-home "subwaymotion://open?city=bj" 8

echo "== Dark appearance =="
xcrun simctl ui "$UDID" appearance dark || true
sleep 3; shot dark-home
deeplink dark-route "subwaymotion://route?from=$(urlenc 西直门)&to=$(urlenc 国贸)" 8
deeplink dark-line-map "subwaymotion://line-map" 8
xcrun simctl ui "$UDID" appearance light || true

echo "== Hinge postures =="
if brew install artemnovichkov/tap/hinge > "$ART/hinge-install.log" 2>&1; then
  hinge -d "$UDID" posture >> "$ART/hinge.log" 2>&1 || true
  if hinge -d "$UDID" open >> "$ART/hinge.log" 2>&1; then
    sleep 6; shot posture-open-route
    deeplink posture-open-line-map "subwaymotion://line-map" 8
    deeplink posture-open-search "subwaymotion://search?station=$(urlenc 西直门)" 8
    hinge -d "$UDID" orient landscape-left >> "$ART/hinge.log" 2>&1 || log "WARN hinge orient landscape failed"
    sleep 6; shot posture-open-landscape
    hinge -d "$UDID" orient portrait >> "$ART/hinge.log" 2>&1 || true
    sleep 4
  else
    log "WARN hinge open failed (see hinge.log)"
  fi
  if hinge -d "$UDID" half >> "$ART/hinge.log" 2>&1; then
    sleep 6; shot posture-half
  else
    log "WARN hinge half failed (see hinge.log)"
  fi
  if hinge -d "$UDID" close >> "$ART/hinge.log" 2>&1; then
    sleep 6; shot posture-closed-again
  else
    log "WARN hinge close failed (see hinge.log)"
  fi
  hinge -d "$UDID" posture >> "$ART/hinge.log" 2>&1 || true
else
  log "WARN hinge install failed (see hinge-install.log)"
fi

echo "== Languages (system language + relaunch) =="
for LANG in zh-Hant en; do
  xcrun simctl terminate "$UDID" "$APP_ID" 2>/dev/null || true
  xcrun simctl spawn "$UDID" defaults write NSGlobalDomain AppleLanguages -array "$LANG" || true
  xcrun simctl spawn "$UDID" defaults write "$APP_ID" AppleLanguages -array "$LANG" || true
  xcrun simctl launch "$UDID" "$APP_ID" >> "$ART/launch.log" 2>&1 || true
  sleep 12; shot "lang-$LANG-home"
  deeplink "lang-$LANG-search" "subwaymotion://search?station=$(urlenc 西直门)" 8
done
xcrun simctl spawn "$UDID" defaults write NSGlobalDomain AppleLanguages -array "zh-Hans" || true
xcrun simctl spawn "$UDID" defaults write "$APP_ID" AppleLanguages -array "zh-Hans" || true

xcrun simctl spawn "$UDID" launchctl list 2>/dev/null | grep -i -E "subway|SubwayLite" >> "$SUMMARY" \
  || log "WARN app process not found at end (crash?)"
ls -la "$ART"
cat "$SUMMARY"
log "RESULT done home_after_sec=${HOME_AT:-unknown}"

# rerun 2026-12-17 07:19 CST: previous Codemagic Duo build #3 (2c5f9f5) was canceled mid-step; user asked to run now.
