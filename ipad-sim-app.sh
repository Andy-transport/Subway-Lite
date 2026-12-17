#!/bin/bash
# iPad Pro 13-inch simulator: install 轻地铁, capture App Store screenshots.
# Runs on Codemagic mac_mini_m2 / Xcode 27.2, branch ipad-sim-test only.
# Adapted from duo-sim-app.sh (iter3 fixes kept):
#  - simulator build copy inside the clone (no /tmp, App Intents paths)
#  - App Intents metadata strict checks downgraded in simulator copy only
#  - Info.plist platform keys patched with python plistlib (NOT plutil -json,
#    which truncated the plist in Duo iter2) and verified afterwards
# Iter2 (build #1 failed: M5-16GB booted during the heavy compile,
# SpringBoard never came up in 900s, screenshots failed): build FIRST,
# then boot the lighter exact-name M5 (12GB), fall back to M4 (8GB),
# with device-state + screenshot errors logged each poll.
# Iter3 (GitHub run #1 succeeded but every shot was stuck on the
# What's New welcome page, and simctl openurl raised the system
# 'Open in 轻地铁?' dialog): simulator copy patches reportWhatsNew
# off, deep links go through the app's own metro-pending-deeplink
# defaults stash + relaunch (no dialog), SpringBoard restarts after
# setting zh-Hans so the status-bar date localizes.
# Iter4: app source pinned to 26B18 commit 16acf5f via workflow
# second checkout (APP_ROOT=b18-src), adds a
# LANDSCAPE set (2752x2064) after the portrait set: reinstall the
# same bundle with Info.plist orientations locked to landscape
# (simulator copy only), consent/defaults survive the reinstall.
# Store shots: portrait + landscape, light, zh-Hans, status bar 9:41,
# expected 2064x2752; each store PNG also exported as JPEG (no alpha,
# App Store Connect rejects alpha channels).
set -u
set -o pipefail
ROOT="$PWD"
ART="$ROOT/ipad-artifacts"
mkdir -p "$ART"
SUMMARY="$ART/summary.txt"
: > "$SUMMARY"
log() { echo "[ipad] $*"; echo "$*" >> "$SUMMARY"; }
APP_ID="com.SubwayLite.Au"
# Iter5: GitHub runners are UTC; at 03:xx UTC Beijing metro is
# outside operating hours, so route search was gated and fields
# cleared (history entry only). Pin app timezone to Shanghai.
export SIMCTL_CHILD_TZ="Asia/Shanghai"

shot() { # shot <name>
  if xcrun simctl io "$UDID" screenshot --mask=black "$ART/$1.png" 2>/dev/null; then
    local w h
    w=$(sips -g pixelWidth  "$ART/$1.png" | awk '/pixelWidth/  {print $2}')
    h=$(sips -g pixelHeight "$ART/$1.png" | awk '/pixelHeight/ {print $2}')
    log "shot $1 ok ${w}x${h}"
  else
    log "WARN shot $1 failed"
  fi
}
store_shot() { # store_shot <name> : PNG + JPEG, size must be 2064x2752
  shot "$1"
  if [ -f "$ART/$1.png" ]; then
    sips -s format jpeg -s formatOptions 95 "$ART/$1.png" --out "$ART/$1.jpg" >/dev/null 2>&1 \
      && log "store_jpeg $1.jpg ok" || log "WARN store_jpeg $1 failed"
  fi
}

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

echo "== Pick iPad Pro 13-inch device type (prefer M5, then M4) =="
xcrun simctl list devicetypes -j > "$ART/devicetypes.json"
DEVICE_TYPE=$(python3 - "$ART/devicetypes.json" <<'PY'
import json, sys
d = json.load(open(sys.argv[1]))
types = d.get("devicetypes", [])
def pick(pred):
    for t in types:
        if pred(t.get("name", ""), t.get("identifier", "")):
            return t["identifier"]
    return ""
for pred in (
    lambda n, i: n == "iPad Pro 13-inch (M5)",
    lambda n, i: n == "iPad Pro 13-inch (M4)",
    lambda n, i: "iPad-Pro-13-inch" in i,
    lambda n, i: "iPad Pro 13" in n,
):
    got = pick(pred)
    if got:
        print(got)
        break
PY
)
if [ -z "$DEVICE_TYPE" ]; then
  log "FAIL no iPad Pro 13-inch device type on this runner"
  xcrun simctl list devicetypes | grep -i ipad >> "$SUMMARY" || true
  exit 2
fi
log "device_type=$DEVICE_TYPE"

FALLBACK_TYPE=$(python3 - "$ART/devicetypes.json" <<'PYEOF'
import json, sys
d = json.load(open(sys.argv[1]))
for t in d.get("devicetypes", []):
    if t.get("name") == "iPad Pro 13-inch (M4)":
        print(t["identifier"]); break
PYEOF
)
log "fallback_device_type=${FALLBACK_TYPE:-none}"

echo "== Pick newest available iOS runtime supporting it =="
xcrun simctl list runtimes -j > "$ART/runtimes.json"
RUNTIME=$(python3 - "$ART/runtimes.json" "$DEVICE_TYPE" <<'PY'
import json, sys
d = json.load(open(sys.argv[1]))
want = sys.argv[2]
cands = []
for r in d.get("runtimes", []):
    if not r.get("isAvailable", True):
        continue
    if not r.get("identifier", "").startswith("com.apple.CoreSimulator.SimRuntime.iOS"):
        continue
    types = [t.get("identifier", "") for t in r.get("supportedDeviceTypes", [])]
    if want in types:
        cands.append((r.get("version", ""), r["identifier"]))
cands.sort()
print(cands[-1][1] if cands else "")
PY
)
if [ -z "$RUNTIME" ]; then log "FAIL no iOS runtime supports $DEVICE_TYPE"; exit 3; fi
log "runtime=$RUNTIME"

log "boot deferred until after simulator build (iter2)"

echo "== Build simulator app (patched copy inside clone, branch build.sh untouched) =="
APP_ROOT="${APP_ROOT:-$ROOT}"
log "app_root=$APP_ROOT"
BUILD_DIR="$ROOT/ipad-sim-build-copy"
rm -rf "$BUILD_DIR"; mkdir -p "$BUILD_DIR"
rsync -a --exclude .git --exclude build --exclude ipad-artifacts \
  --exclude ipad-sim-build-copy "$APP_ROOT/" "$BUILD_DIR/"
cd "$BUILD_DIR"
sed -i '' \
  -e 's/-sdk iphoneos/-sdk iphonesimulator/g' \
  -e 's/--sdk iphoneos/--sdk iphonesimulator/g' \
  -e 's/arm64-apple-ios16\.0/arm64-apple-ios16.0-simulator/g' \
  -e 's/arm64-apple-ios16\.1/arm64-apple-ios16.1-simulator/g' \
  -e 's/"iphoneos", \["iPhoneOS"\]/"iphonesimulator", ["iPhoneSimulator"]/g' \
  -e 's/--platform iphoneos/--platform iphonesimulator/g' \
  build.sh
python3 - <<'PY'
import re
src = open('build.sh').read()
subs = [
  (r'(ERROR: App Intents metadata missing at canonical path[^\n]*\n)\s*exit 1',
   r'\1  echo "WARN(simulator): App Intents metadata missing; continuing (Siri not tested in simulator)"'),
  (r'(ERROR: widget App Intents metadata missing at canonical path[^\n]*\n)\s*exit 1',
   r'\1  echo "WARN(simulator): widget App Intents metadata missing; continuing"'),
]
for pat, rep in subs:
    src, n = re.subn(pat, rep, src)
    print("simulator patch applied x%d: %s" % (n, pat[:60]))
lines = src.split("\n")
patched = 0
for i, line in enumerate(lines):
    if "exit 1" in line and ("extract.actionsdata" in line or "autoShortcuts" in line):
        lines[i] = line.replace("exit 1", "true")
        patched += 1
print("simulator inline metadata checks downgraded x%d" % patched)
open('build.sh', 'w').write("\n".join(lines))
PY
# Simulator-only: skip first-launch What's New welcome pages so
# screenshots land on real pages (branch sources untouched).
sed -i '' 's/reportWhatsNew() {/reportWhatsNew() { return; \/\/ simulator-screenshots/' web/template.html web/offline/index.html
grep -c "simulator-screenshots" web/template.html web/offline/index.html || true
# Simulator-only: meeting/city/Siri pages open from defaults flags
# (simctl has no tap). Generic patches + evidence logging: B18
# declarations may differ from newer source.
grep -rn "meetingOpen\|cityPickerOpen" app/TransferView.swift 2>&1 | head -8 >> "$SUMMARY" || true
ls app/TransferView.swift app/AppDelegate.swift app/SettingsHosting.swift >> "$SUMMARY" 2>&1 || true
grep -n "currentTab" app/AppDelegate.swift 2>&1 | head -8 >> "$SUMMARY" || true
grep -n "initialRoute" app/SettingsHosting.swift 2>&1 | head -8 >> "$SUMMARY" || true
python3 - <<'PYEOF' >> "$SUMMARY" 2>&1
import re
def patch(path, subs):
    try: src=open(path).read()
    except Exception as e: print('patch skip',path,e); return
    for pat,rep in subs:
        src,n=re.subn(pat,rep,src,count=1 if ('onAppear' in pat or 'seedHistory' in pat) else 0); print('sim patch',path,pat[:40],'x',n)
    open(path,'w').write(src)
patch('app/TransferView.swift',[
 (r'(meetingOpen\s*:\s*Bool\s*=\s*)false', r'\1UserDefaults.standard.bool(forKey: "sim-shot-meeting")'),
 (r'(cityPickerOpen\s*:\s*Bool\s*=\s*)false', r'\1UserDefaults.standard.bool(forKey: "sim-shot-city")'),
])
patch('app/TransferView.swift',[
 (r'(seedHistoryFromWebIfNeeded\(\))', r'\1; DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) { [weak self] in if UserDefaults.standard.bool(forKey: "sim-shot-meeting") { self?.meetingOpen = true }; if UserDefaults.standard.bool(forKey: "sim-shot-city") { self?.cityPickerOpen = true } }'),
])
patch('app/AppDelegate.swift',[
 (r'(currentTab\s*=\s*)"transfer"', r'\1(UserDefaults.standard.string(forKey: "sim-shot-tab") ?? "transfer")'),
])
patch('app/SettingsHosting.swift',[
 (r'(if let r = initialRoute \{ p\.append\(r\) \})', r'\1\n        if UserDefaults.standard.bool(forKey: "sim-shot-siri") { p.append(SettingsRoute.siri) }'),
])
PYEOF
echo "-- remaining iphoneos refs (comments ok) --"
grep -n "iphoneos" build.sh | head -n 20 || true
if bash build.sh > "$ART/build.log" 2>&1; then
  log "simulator_build=ok"
else
  log "FAIL simulator_build (see build.log tail)"
  tail -n 80 "$ART/build.log"
  log "no simulator yet (boot is after build)"
  exit 5
fi
tail -n 20 "$ART/build.log"
cd "$ROOT"

echo "== Boot iPad simulator (after build; M5 first, M4 fallback) =="
HOME_AT=""
UDID=""
boot_attempt() { # boot_attempt <device-type> <label> ; sets UDID on success
  local dtype="$1" label="$2"
  local uid start elapsed sb_pid sb_prev="" stats is_boot state
  uid=$(xcrun simctl create "iPad-Pro-13-QA-$label" "$dtype" "$RUNTIME") || {
    log "boot_attempt $label create failed"; return 1; }
  log "boot_attempt $label type=$dtype udid=$uid"
  xcrun simctl boot "$uid" > "$ART/boot-$label.log" 2>&1
  log "boot_attempt $label boot_exit=$? $(cat "$ART/boot-$label.log")"
  start=$(date +%s)
  while :; do
    elapsed=$(( $(date +%s) - start ))
    state=$(xcrun simctl list devices | grep "$uid" | head -1)
    if xcrun simctl io "$uid" screenshot --mask=black "$ART/boot-poll-$label.png" 2>"$ART/shot-$label.err"; then
      stats=$(is_boot_or_black "$ART/boot-poll-$label.png" 2>/dev/null); is_boot=$?
    else
      stats="screenshot_failed: $(head -c 200 "$ART/shot-$label.err")"; is_boot=0
    fi
    sb_pid=$(xcrun simctl spawn "$uid" launchctl list 2>/dev/null | grep -i springboard | awk '{print $1}' | head -1)
    log "boot_poll $label elapsed=${elapsed}s $stats springboard_pid=${sb_pid:-none} state=$state"
    if [ "$is_boot" -ne 0 ] && [ -n "$sb_pid" ] && [ "$sb_pid" = "$sb_prev" ]; then
      UDID="$uid"; HOME_AT=$elapsed
      log "home_screen_confirmed label=$label after_sec=$elapsed udid=$UDID"
      return 0
    fi
    sb_prev="$sb_pid"
    if [ "$elapsed" -ge 300 ]; then
      log "boot_attempt $label gave up after ${elapsed}s; shutting down"
      xcrun simctl shutdown "$uid" 2>/dev/null || true
      xcrun simctl delete "$uid" 2>/dev/null || true
      return 1
    fi
    sleep 20
  done
}
if ! boot_attempt "$DEVICE_TYPE" m5; then
  if [ -n "$FALLBACK_TYPE" ] && [ "$FALLBACK_TYPE" != "$DEVICE_TYPE" ]; then
    boot_attempt "$FALLBACK_TYPE" m4 || { log "FAIL both iPad boot attempts"; exit 6; }
  else
    log "FAIL iPad boot attempt and no fallback"; exit 6
  fi
fi
log "udid=$UDID"

echo "== Simplified Chinese + pinned status bar =="
xcrun simctl spawn "$UDID" defaults write NSGlobalDomain AppleLanguages -array "zh-Hans" || true
xcrun simctl spawn "$UDID" defaults write NSGlobalDomain AppleLocale -string "zh_CN" || true
xcrun simctl spawn "$UDID" defaults write "$APP_ID" AppleLanguages -array "zh-Hans" || true
xcrun simctl spawn "$UDID" launchctl kickstart -k system/com.apple.SpringBoard 2>/dev/null || true
sleep 12
xcrun simctl ui "$UDID" appearance light || true
xcrun simctl status_bar "$UDID" override \
  --time "9:41" --batteryState charged --batteryLevel 100 \
  --wifiBars 3 --cellularBars 4 2>&1 | tee "$ART/status-bar.log" || \
  log "WARN status_bar override failed"
shot ipad-home

APP="$BUILD_DIR/build/Payload/Subway Tools.app"
if [ ! -d "$APP" ]; then log "FAIL app bundle missing: $APP"; exit 7; fi
# Main app only for screenshots; extensions/Watch are device-oriented.
rm -rf "$APP/PlugIns" "$APP/Watch"
log "skipped_extensions=PlugIns,Watch (main app only)"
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
print('version:', d2.get('CFBundleShortVersionString'), d2.get('CFBundleVersion'))
print('device_family:', d2.get('UIDeviceFamily'))
PYEOF
plutil -extract CFBundleIdentifier raw "$APP/Info.plist" | tee -a "$SUMMARY"
codesign -f -s - --entitlements "$BUILD_DIR/app/SubwayTools.entitlements" "$APP" || {
  log "FAIL codesign app bundle"; exit 8; }

echo "== Install + first launch (welcome / privacy, not store shots) =="
xcrun simctl privacy "$UDID" grant all "$APP_ID" 2>/dev/null || true
if xcrun simctl install "$UDID" "$APP" 2>&1 | tee "$ART/install.log"; then
  log "install=ok"
else
  log "FAIL install"; exit 9
fi
xcrun simctl privacy "$UDID" grant all "$APP_ID" || true
# Beijing location so nearby-station UI has something real to show.
xcrun simctl location "$UDID" set 39.9401,116.3556 2>/dev/null || \
  log "WARN simctl location set failed"
if ! xcrun simctl launch "$UDID" "$APP_ID" 2>&1 | tee "$ART/launch.log"; then
  log "FAIL launch (see launch.log)"
  shot launch-failed
  exit 10
fi
sleep 10; shot first-launch-10s
sleep 15; shot first-launch-25s

echo "== Seed consent (test setup only) + relaunch =="
xcrun simctl terminate "$UDID" "$APP_ID" 2>/dev/null || true
xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-privacyPolicyVersion "2026-12-08" \
  && log "seeded_privacy_consent=2026-12-08" || log "WARN seeding consent failed"
xcrun simctl launch "$UDID" "$APP_ID" 2>&1 | tee -a "$ART/launch.log"
sleep 18
# Re-pin status bar in case the app reset it.
xcrun simctl status_bar "$UDID" override \
  --time "9:41" --batteryState charged --batteryLevel 100 \
  --wifiBars 3 --cellularBars 4 >/dev/null 2>&1 || true
store_shot store-01-home

deeplink() { # deeplink <name> <url> <wait-sec>
  # Via the app's own pending-deeplink stash (consumed on
  # didBecomeActive) + relaunch: simctl openurl raises the system
  # "Open in 轻地铁?" dialog, which ruined iter2's shots.
  log "deeplink $1 $2"
  xcrun simctl terminate "$UDID" "$APP_ID" 2>/dev/null || true
  xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-pending-deeplink "$2" \
    || log "WARN pending-deeplink write failed for $1"
  xcrun simctl launch "$UDID" "$APP_ID" >> "$ART/launch.log" 2>&1 \
    || log "WARN relaunch failed for $1"
  sleep "${3:-8}"
  xcrun simctl status_bar "$UDID" override \
    --time "9:41" --batteryState charged --batteryLevel 100 \
    --wifiBars 3 --cellularBars 4 >/dev/null 2>&1 || true
  store_shot "$1"
}
urlenc() { python3 -c "import sys,urllib.parse;print(urllib.parse.quote(sys.argv[1]))" "$1"; }

echo "== Iter5: portrait/dark sets skipped, targeted landscape only =="

echo "== Landscape set: lock orientations in plist, reinstall =="
xcrun simctl terminate "$UDID" "$APP_ID" 2>/dev/null || true
python3 - "$APP/Info.plist" <<'PYEOF'
import plistlib, sys
path = sys.argv[1]
d = plistlib.load(open(path, 'rb'))
land = ['UIInterfaceOrientationLandscapeLeft',
        'UIInterfaceOrientationLandscapeRight']
d['UISupportedInterfaceOrientations'] = land
d['UISupportedInterfaceOrientations~ipad'] = land
d['UIRequiresFullScreen'] = True
plistlib.dump(d, open(path, 'wb'))
print('landscape plist ok')
PYEOF
codesign -f -s - --entitlements "$BUILD_DIR/app/SubwayTools.entitlements" "$APP" \
  || log "WARN landscape codesign failed"
if xcrun simctl install "$UDID" "$APP" >> "$ART/install.log" 2>&1; then
  log "landscape_install=ok"
else
  log "WARN landscape install failed"
fi
xcrun simctl privacy "$UDID" grant all "$APP_ID" 2>/dev/null || true
xcrun simctl launch "$UDID" "$APP_ID" >> "$ART/launch.log" 2>&1 || true
sleep 18
xcrun simctl status_bar "$UDID" override \
  --time "9:41" --batteryState charged --batteryLevel 100 \
  --wifiBars 3 --cellularBars 4 >/dev/null 2>&1 || true
store_shot land-20-home
# Iter8: meeting + city pages via defaults flags (simctl has no tap).
xcrun simctl terminate "$UDID" "$APP_ID" 2>/dev/null || true
xcrun simctl spawn "$UDID" defaults write "$APP_ID" sim-shot-meeting -bool true || true
xcrun simctl launch "$UDID" "$APP_ID" >> "$ART/launch.log" 2>&1 || true
sleep 40
xcrun simctl status_bar "$UDID" override --time "9:41" --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4 >/dev/null 2>&1 || true
store_shot land-21-meeting
xcrun simctl terminate "$UDID" "$APP_ID" 2>/dev/null || true
xcrun simctl spawn "$UDID" defaults write "$APP_ID" sim-shot-meeting -bool false || true
xcrun simctl spawn "$UDID" defaults write "$APP_ID" sim-shot-city -bool true || true
xcrun simctl launch "$UDID" "$APP_ID" >> "$ART/launch.log" 2>&1 || true
sleep 40
xcrun simctl status_bar "$UDID" override --time "9:41" --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4 >/dev/null 2>&1 || true
store_shot land-23-city-switch
xcrun simctl terminate "$UDID" "$APP_ID" 2>/dev/null || true
xcrun simctl spawn "$UDID" defaults write "$APP_ID" sim-shot-city -bool false || true
# Siri page: native Settings route via defaults flags.
xcrun simctl spawn "$UDID" defaults write "$APP_ID" sim-shot-tab "more" || true
xcrun simctl spawn "$UDID" defaults write "$APP_ID" sim-shot-siri -bool true || true
xcrun simctl launch "$UDID" "$APP_ID" >> "$ART/launch.log" 2>&1 || true
sleep 40
xcrun simctl status_bar "$UDID" override --time "9:41" --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4 >/dev/null 2>&1 || true
store_shot land-22-siri

xcrun simctl spawn "$UDID" launchctl list 2>/dev/null | grep -i -E "subway|SubwayLite" >> "$SUMMARY" \
  || log "WARN app process not found at end (crash?)"
echo "== Store shot sizes (portrait 2064x2752, landscape 2752x2064) =="
for f in "$ART"/store-*.png "$ART"/land-*.png; do
  [ -f "$f" ] || continue
  w=$(sips -g pixelWidth  "$f" | awk '/pixelWidth/  {print $2}')
  h=$(sips -g pixelHeight "$f" | awk '/pixelHeight/ {print $2}')
  log "size $(basename "$f") ${w}x${h}"
done
ls -la "$ART"
cat "$SUMMARY"
log "RESULT done home_after_sec=${HOME_AT:-unknown}"
