#!/bin/bash
# iOS 26 simulator test: 轻地铁 26C54 (run #6, iOS26 crash report 2026-12-21) on iPhone 16 Pro Max / iOS 26.x.
# User 2026-12-19: 「跑一个iOS26模拟器」「iPhone16promax」「轻地铁」.
# Runs on GitHub Actions cloud Mac (branch ios26-sim-test only).
# Adapted from ipad-sim-app.sh (442 lines, proven) + duo-sim-app.sh
# core-batch page logic (932 lines). Key points kept from those:
#  - build FIRST, boot after (iPad iter2: booting during the heavy
#    compile starved SpringBoard for 900s)
#  - simulator build copy inside the clone (no /tmp, App Intents
#    recorded paths), App Intents metadata strict checks downgraded
#    in the simulator copy only, reportWhatsNew patched off
#  - Info.plist platform keys via python plistlib (NOT plutil -json,
#    which truncated the plist in Duo iter2), verified afterwards
#  - PlugIns/Watch removed (main app only, iPad script), ad-hoc sign
#  - deep links via metro-pending-deeplink defaults + relaunch
#    (simctl openurl raises the system 'Open in 轻地铁?' dialog)
#  - zh-Hans via defaults + SpringBoard kickstart only (iPad
#    script, proven; NO whole-simulator restart -- run #3 died
#    exactly there, see run history below), light appearance,
#    status bar 9:41,
#    SIMCTL_CHILD_TZ=Asia/Shanghai (GitHub runners are UTC; route
#    search is gated outside Beijing operating hours)
#  - metro-sim-clock=10:00 departTime pin for the route page
#    (Duo run #19 lesson: 23:37 route/island cells wasted)
# NEW here: the runtime MUST be iOS 26.x. Probe first, prefer the
# newest preinstalled 26.x; if none, download a 26.x runtime with
# xcodebuild -downloadPlatform iOS -buildVersion <26.x> (Apple doc
# syntax; -buildVersion takes the marketing version, e.g. 18.0).
# If no iOS 26.x runtime can be obtained, FAIL loudly listing what
# IS available. NEVER fall back to iOS 27 and call it iOS 26.
# Compile toolchain stays Xcode 27.3 (same as the device build):
# this tests the 27.3-built package running on iOS 26.
# Code pinned to native-26h 6a4ae09 = 26C40 (latest delivered /
# installable build at run #5 time, 2026-12-20 19:31 internal +
# external TestFlight; C41 batch still in progress in another
# thread, not delivered, so not pinned); Info.plist
# MetroTrainBuild verified, mismatch stops the run.
# Run history: run #1 (historical, 26C07) failed compiling at the
# 16.0 target; run #2 (historical, 26C07) succeeded on iOS 26.5
# and shot 01/02, then CoreSimulator connection interrupted
# (code 53) and 03-08 were unshot. Run #3 adds disconnect
# self-healing (health check before each page, reboot/recreate
# + relaunch + retry current page, max 2 heals) and 25s simctl
# timeouts, and adds 01b-glass-off: the iOS-26-only partial
# Liquid Glass offer page (C10 source: dismissWhatsNewPage ->
# wasWelcome && GlassSettings.isIOS26 &&
# !metro-glass-partial-asked -> showPartialGlassPage). The
# natural path needs tapping through privacy + welcome, which
# simctl cannot do, and the reportWhatsNew-off sim patch
# bypasses the welcome page (hence the glass page) entirely;
# so 01b is forced via a simulator-only deeplink host that
# calls the real showPartialGlassPage() -- it verifies the
# page renders on iOS 26, NOT the natural first-install flow.
# Run #3 (26C10) failed in the BOOT phase, before install: first
# boot reached home in 194s, then the zh-Hans whole-simulator
# restart left the device Shutdown and it never came back;
# boot_poll waited the full 620s on a Shutdown device and FAILed
# with 01/01b/02-08 all unshot (boot.log empty: the restart's
# boot failure was never checked). Run #4 fixes the boot phase:
# no restart for language (defaults + SpringBoard kickstart,
# iPad-script style -- chosen over pre-seeding the device data
# dir's .GlobalPreferences.plist because kickstart is proven in
# the iPad runs and does not depend on device-dir layout or
# cfprefsd caching; a not-fully-localized status-bar date is
# acceptable and recorded), boot_poll re-boots a Shutdown
# device immediately and logs every boot command's exit/output,
# boot cap 300s then delete+recreate once, screenshot timeout
# back to 60s (25s was too tight on a slow runner; spawn-class
# calls stay 25s, health check 15s). Run #4 also adds
# 09-timetable (user 2026-12-19 「拿时刻表那个页面」, minute-
# circle glass rendering on iOS 26, original PNG uncompressed):
# the shipped timetable deeplink host only opens a line's
# station list, and the real full-day page
# (StationsFullDayTimetableView) is a NavigationLink push from
# station detail with no deeplink, so a simulator-only patch
# auto-pushes it from 西直门 detail when the sim-shot-timetable
# defaults flag is set (prefer 2号线, first direction with a
# full-day table -- same choice as the detail 时刻表 button).
# Run #4 (historical, 26C10) succeeded 27m14s: all nine pages
# shot, one heal (06-settings disconnect, reboot same UDID).
# Run #5 (26C40, user 2026-12-20 「跑一下」) keeps the nine
# pages comparable and adds 10-construction-map: the C39/C40
# 48-city 建设地图. Mechanism verified in C40 source
# 6a4ae09: defaults metro-plan-search=true （建设图检索，
# SettingsStore reads it at init) + metro-map-geo=true +
# metro-map-plangeo=true + metro-map-dec2026=false, then
# relaunch into the map tab (tab index 1); mapGeoMode/
# mapPlanGeoMode are read from defaults at VC creation and
# entering the map tab presents the native MapKit map in
# planmap mode. No sim patch needed for 10; audit must
# confirm it is the construction map, not the line map.
set -u
set -o pipefail
ROOT="$PWD"
ART="$ROOT/ios26-artifacts"
mkdir -p "$ART"
SUMMARY="$ART/summary.txt"
: > "$SUMMARY"
log() { echo "[ios26] $*"; echo "$*" >> "$SUMMARY"; }
APP_ID="com.SubwayLite.Au"
PIN_SHA="7cfabb316a0fd60fb34c0ee89fa2ff74d5358940"
PIN_BUILD="26C54"
export TZ="Asia/Shanghai"
export SIMCTL_CHILD_TZ="Asia/Shanghai"
SCRIPT_START=$(date +%s)

run_to() { # run_to <sec> <label> <cmd...>: hard timeout, log+continue
  local sec="$1" label="$2"; shift 2
  "$@" & local pid=$!
  ( sleep "$sec"; pkill -9 -P "$pid" 2>/dev/null; kill -9 "$pid" 2>/dev/null ) >/dev/null 2>&1 & local watcher=$!
  wait "$pid" 2>/dev/null; local rc=$?
  pkill -9 -P "$watcher" 2>/dev/null; kill -9 "$watcher" 2>/dev/null; wait "$watcher" 2>/dev/null
  if [ "$rc" -ge 128 ]; then log "WARN timeout/killed (${sec}s): $label"; return 124; fi
  return "$rc"
}
# Every simctl call capped (default 25s for spawn-class calls:
# run #2's CoreSimulator disconnect burned 60s per call per
# page. Screenshots explicitly use SIMCTL_TO=60 -- run #3 showed
# 25s is too tight for screenshots on a slow runner, boot_poll
# included. Health check 15s, install 300s.)
xcrun() { run_to "${SIMCTL_TO:-25}" "xcrun $*" command xcrun "$@"; }

# --- Boot helpers (run #4) ---
# Every boot/shutdown goes through these so exit code + output
# land in summary AND boot.log (run #3: boot.log empty, the
# failed restart boot went unnoticed for 620s).
boot_device() { # boot_device <label>
  local label="$1" out rc
  out=$(SIMCTL_TO=60 xcrun simctl boot "$UDID" 2>&1); rc=$?
  echo "boot_device label=$label udid=$UDID exit=$rc output=${out:-<empty>}" >> "$ART/boot.log"
  log "boot_device label=$label exit=$rc output=${out:-<empty>}"
  return "$rc"
}
shutdown_device() { # shutdown_device <label>
  local label="$1" out rc
  out=$(xcrun simctl shutdown "$UDID" 2>&1); rc=$?
  echo "shutdown_device label=$label udid=$UDID exit=$rc output=${out:-<empty>}" >> "$ART/boot.log"
  log "shutdown_device label=$label exit=$rc output=${out:-<empty>}"
  return "$rc"
}
# Language without a whole-simulator restart (run #4; iPad
# script does exactly this and its runs passed): write the
# defaults, kickstart SpringBoard only. The app reads
# AppleLanguages at launch, so app UI is zh-Hans; the status
# bar date may stay unlocalized -- recorded, acceptable.
apply_zh_hans() { # apply_zh_hans <label>
  xcrun simctl spawn "$UDID" defaults write NSGlobalDomain AppleLanguages -array "zh-Hans" || true
  xcrun simctl spawn "$UDID" defaults write NSGlobalDomain AppleLocale -string "zh_CN" || true
  xcrun simctl spawn "$UDID" defaults write "$APP_ID" AppleLanguages -array "zh-Hans" || true
  local out rc
  out=$(xcrun simctl spawn "$UDID" launchctl kickstart -k system/com.apple.SpringBoard 2>&1); rc=$?
  echo "springboard_kickstart label=$1 exit=$rc output=${out:-<empty>}" >> "$ART/boot.log"
  log "system_language=zh-Hans/zh_CN label=$1 springboard_kickstart_exit=$rc (no simulator restart; status-bar date may stay unlocalized)"
  sleep 12
}

# --- Disconnect self-healing (run #3) ---
# Run #2 evidence: after 02-home-ride, CoreSimulatorService
# connection interrupted (NSPOSIXErrorDomain code 53) and every
# later simctl call timed out; app had launched fine twice, no
# crash evidence. Heal = reboot same UDID, else recreate the
# device (same type+runtime), reinstall the built bundle,
# re-seed, relaunch, retry the current page once. Max 2 heals
# per run; beyond that remaining pages are marked unshot.
HEAL_COUNT=0
HEAL_MAX=2
APP_READY=0
CONSENT_SEEDED=0
health_check() { # 15s device-connection probe
  if SIMCTL_TO=15 xcrun simctl spawn "$UDID" launchctl list >/dev/null 2>&1; then
    log "health_check ok udid=$UDID"
    return 0
  fi
  log "WARN health_check FAILED udid=$UDID (CoreSimulator connection?)"
  return 1
}
reapply_device_settings() {
  xcrun simctl ui "$UDID" appearance light >/dev/null 2>&1 || true
  pin_status_bar
  xcrun simctl privacy "$UDID" grant all "$APP_ID" >/dev/null 2>&1 || true
  xcrun simctl location "$UDID" set 39.9401,116.3556 >/dev/null 2>&1 || true
}
relaunch_app() {
  xcrun simctl terminate "$UDID" "$APP_ID" >/dev/null 2>&1 || true
  if xcrun simctl launch "$UDID" "$APP_ID" >> "$ART/launch.log" 2>&1; then
    sleep 12; pin_status_bar; return 0
  fi
  log "WARN relaunch_app failed udid=$UDID"
  return 1
}
heal_simulator() { # heal_simulator <reason>
  if [ "$APP_READY" != "1" ]; then
    log "heal_skipped reason=$1 (app bundle not ready yet)"
    return 1
  fi
  if [ "$HEAL_COUNT" -ge "$HEAL_MAX" ]; then
    log "heal_exhausted reason=$1 count=$HEAL_COUNT max=$HEAL_MAX; remaining pages unshot"
    return 1
  fi
  HEAL_COUNT=$((HEAL_COUNT + 1))
  log "heal_attempt $HEAL_COUNT/$HEAL_MAX reason=$1 udid=$UDID"
  # Step 1: reboot the same device (data/defaults survive).
  shutdown_device "heal$HEAL_COUNT" || true
  sleep 5
  boot_device "heal$HEAL_COUNT" || true
  if boot_poll "heal$HEAL_COUNT" 300; then
    reapply_device_settings
    if relaunch_app && health_check; then
      log "heal_result ok attempt=$HEAL_COUNT mode=reboot_same_udid udid=$UDID"
      return 0
    fi
    log "WARN heal reboot_same_udid booted but relaunch/health failed; recreating"
  else
    log "WARN heal reboot_same_udid did not reach home screen; recreating"
  fi
  # Step 2: delete + recreate (same device type + runtime),
  # reinstall the already-built bundle, re-seed, relaunch.
  shutdown_device "heal$HEAL_COUNT-recreate" || true
  xcrun simctl delete "$UDID" >> "$ART/boot.log" 2>&1 || true
  local new_udid
  new_udid=$(xcrun simctl create "iPhone-16-Pro-Max-iOS26-QA-heal$HEAL_COUNT" "$DEVICE_TYPE" "$RUNTIME") || {
    log "heal_result FAILED attempt=$HEAL_COUNT mode=recreate create_failed"
    return 1
  }
  UDID="$new_udid"
  log "heal_recreated udid=$UDID"
  boot_device "heal$HEAL_COUNT-new" || true
  boot_poll "heal$HEAL_COUNT-new" 300 || {
    log "heal_result FAILED attempt=$HEAL_COUNT mode=recreate boot_failed"
    return 1
  }
  # zh-Hans without a whole-simulator restart (run #4).
  apply_zh_hans "heal$HEAL_COUNT-new"
  boot_poll "heal$HEAL_COUNT-zh" 180 || {
    log "heal_result FAILED attempt=$HEAL_COUNT mode=recreate zh_home_not_reconfirmed"
    return 1
  }
  if ! SIMCTL_TO=300 xcrun simctl install "$UDID" "$APP" >> "$ART/install.log" 2>&1; then
    log "heal_result FAILED attempt=$HEAL_COUNT mode=recreate install_failed"
    return 1
  fi
  log "heal_reinstall=ok"
  reapply_device_settings
  if [ "$CONSENT_SEEDED" = "1" ]; then
    xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-privacyPolicyVersion "$PRIVACY_VERSION" || true
    xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-welcomeSeen -bool true || true
    log "heal_reseeded consent=$PRIVACY_VERSION welcomeSeen=true"
  fi
  if relaunch_app && health_check; then
    log "heal_result ok attempt=$HEAL_COUNT mode=recreate udid=$UDID"
    return 0
  fi
  log "heal_result FAILED attempt=$HEAL_COUNT mode=recreate relaunch_or_health_failed"
  return 1
}
ensure_healthy() { # ensure_healthy <page>: heal once if disconnected
  if health_check; then return 0; fi
  log "health_fail_before_page page=$1"
  if heal_simulator "before_$1"; then return 0; fi
  log "page_unshot $1 (simulator unhealthy, heal failed/exhausted; not faked)"
  return 1
}

shot_once() { # shot_once <name> (60s: 25s too tight, run #3)
  if SIMCTL_TO=60 xcrun simctl io "$UDID" screenshot --mask=black "$ART/$1.png" 2>/dev/null; then
    local w h
    w=$(sips -g pixelWidth  "$ART/$1.png" | awk '/pixelWidth/  {print $2}')
    h=$(sips -g pixelHeight "$ART/$1.png" | awk '/pixelHeight/ {print $2}')
    log "shot $1 ok ${w}x${h}"
    if [ "${w}x${h}" != "1320x2868" ]; then
      log "WARN shot $1 size ${w}x${h} != expected 1320x2868 (recorded as-is)"
    fi
    return 0
  fi
  return 1
}
shot() { # shot <name> : one retry, then unshot (never faked)
  if shot_once "$1"; then return 0; fi
  log "WARN shot $1 failed once; retrying"
  sleep 3
  if shot_once "$1"; then
    log "shot $1 ok_on_retry"
    return 0
  fi
  log "WARN shot $1 failed (page unshot, not faked)"
  return 1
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

echo "== Probe: Xcodes on this runner =="
ls -d /Applications/Xcode*.app 2>/dev/null | tee -a "$SUMMARY" || log "WARN no /Applications/Xcode*.app"
for XC in /Applications/Xcode*.app; do
  [ -d "$XC" ] || continue
  V=$(DEVELOPER_DIR="$XC/Contents/Developer" xcodebuild -version 2>/dev/null | tr '\n' ' ')
  log "xcode_probe $XC => ${V:-unreadable}"
done
log "default_xcodebuild=$(xcodebuild -version 2>/dev/null | tr '\n' ' ')"
df -h / | tail -1 >> "$SUMMARY" || true
git log -1 --oneline >> "$SUMMARY" 2>/dev/null || true
log "branch_head=$(git rev-parse HEAD 2>/dev/null || echo unknown)"
log "pinned_code=$PIN_SHA build=$PIN_BUILD"

echo "== Select Xcode 27.3 toolchain (compile = device toolchain) =="
XCODE_APP=""
for XC in /Applications/Xcode*.app; do
  [ -d "$XC" ] || continue
  V=$(DEVELOPER_DIR="$XC/Contents/Developer" xcodebuild -version 2>/dev/null | head -1)
  if [ "$V" = "Xcode 27.3" ]; then XCODE_APP="$XC"; break; fi
done
if [ -z "$XCODE_APP" ]; then
  log "FAIL Xcode 27.3 not found on this runner (see xcode_probe lines); not compiling with another toolchain and calling it the device build"
  ls -la "$ART"; cat "$SUMMARY"; exit 2
fi
export DEVELOPER_DIR="$XCODE_APP/Contents/Developer"
log "xcode_selected=$XCODE_APP"
xcodebuild -version >> "$SUMMARY" 2>&1 || true
# Record the exact downloadPlatform syntax this Xcode advertises.
xcodebuild -help 2>&1 | grep -i -A2 -B2 "downloadPlatform" > "$ART/xcodebuild-download-help.txt" || true
log "download_help_recorded=ios26-artifacts/xcodebuild-download-help.txt"
grep -i "downloadPlatform" "$ART/xcodebuild-download-help.txt" >> "$SUMMARY" || true

echo "== Probe: device types + runtimes (Xcode 27.3 simctl) =="
xcrun simctl list devicetypes -j > "$ART/devicetypes.json"
xcrun simctl list runtimes -j > "$ART/runtimes.json"
xcrun simctl list runtimes >> "$SUMMARY" 2>&1 || true
DEVICE_TYPE=$(python3 - "$ART/devicetypes.json" <<'PY'
import json, sys
d = json.load(open(sys.argv[1]))
types = d.get("devicetypes", [])
for t in types:
    if t.get("name") == "iPhone 16 Pro Max":
        print(t["identifier"]); break
else:
    for t in types:
        if "iPhone-16-Pro-Max" in t.get("identifier", ""):
            print(t["identifier"]); break
PY
)
if [ -z "$DEVICE_TYPE" ]; then
  log "FAIL no iPhone 16 Pro Max device type in Xcode 27.3 simctl"
  xcrun simctl list devicetypes | grep -i "iphone 1" >> "$SUMMARY" || true
  ls -la "$ART"; cat "$SUMMARY"; exit 3
fi
log "device_type=$DEVICE_TYPE (iPhone 16 Pro Max)"

pick_ios26_runtime() { # newest available iOS 26.x supporting the device
  xcrun simctl list runtimes -j > "$ART/runtimes.json"
  python3 - "$ART/runtimes.json" "$DEVICE_TYPE" <<'PY'
import json, sys
d = json.load(open(sys.argv[1]))
want = sys.argv[2]
cands = []
for r in d.get("runtimes", []):
    if not r.get("isAvailable", True):
        continue
    if not r.get("identifier", "").startswith("com.apple.CoreSimulator.SimRuntime.iOS"):
        continue
    ver = r.get("version", "")
    parts = []
    for p in ver.split("."):
        try: parts.append(int(p))
        except ValueError: parts.append(0)
    if not parts or parts[0] != 26:
        continue
    types = [t.get("identifier", "") for t in r.get("supportedDeviceTypes", [])]
    if types and want not in types:
        continue
    cands.append((parts, ver, r["identifier"]))
cands.sort()
if cands:
    print(cands[-1][2] + " " + cands[-1][1])
PY
}

RUNTIME_LINE=$(pick_ios26_runtime)
if [ -n "$RUNTIME_LINE" ]; then
  log "ios26_runtime_preinstalled=$RUNTIME_LINE"
else
  log "no iOS 26.x runtime preinstalled; trying xcodebuild -downloadPlatform iOS -buildVersion <26.x> (26.5 first)"
  # -buildVersion takes the marketing version (Apple doc example:
  # -buildVersion 18.0). Run #1/#2 evidence: 26.6 is not
  # available for download, 26.5 downloads and works, so 26.5
  # goes first; older 26.x follow, 26.6 last as a fallback in
  # case it appears later. Major=26 check below still applies;
  # never falls back to iOS 27.
  # Total download budget capped so the 90-min job keeps room for
  # build + boot + shots.
  DL_START=$(date +%s)
  for VER in 26.5 26.4 26.3 26.2 26.1 26.0 26.6; do
    if [ $(( $(date +%s) - DL_START )) -ge 2400 ]; then
      log "WARN runtime download budget (2400s) exhausted before $VER"
      break
    fi
    log "runtime_download_attempt buildVersion=$VER"
    if run_to 1500 "downloadPlatform $VER" xcodebuild -downloadPlatform iOS -buildVersion "$VER" \
         >> "$ART/runtime-download.log" 2>&1; then
      log "runtime_download_ok buildVersion=$VER"
    else
      log "WARN runtime download buildVersion=$VER failed/timeout (see runtime-download.log)"
      tail -n 5 "$ART/runtime-download.log" >> "$SUMMARY" || true
    fi
    RUNTIME_LINE=$(pick_ios26_runtime)
    if [ -n "$RUNTIME_LINE" ]; then
      log "ios26_runtime_after_download=$RUNTIME_LINE"
      break
    fi
  done
fi
if [ -z "$RUNTIME_LINE" ]; then
  log "FAIL no iOS 26.x runtime obtainable on this runner; NOT falling back to iOS 27"
  log "available_runtimes_follow:"
  xcrun simctl list runtimes >> "$SUMMARY" 2>&1 || true
  ls -la "$ART"; cat "$SUMMARY"; exit 4
fi
RUNTIME=$(echo "$RUNTIME_LINE" | awk '{print $1}')
RUNTIME_VERSION=$(echo "$RUNTIME_LINE" | awk '{print $2}')
log "runtime=$RUNTIME version=$RUNTIME_VERSION"
case "$RUNTIME_VERSION" in
  26.*) log "runtime_major_check=ok (iOS $RUNTIME_VERSION)" ;;
  *) log "FAIL runtime version $RUNTIME_VERSION is not iOS 26.x; stopping"; exit 4 ;;
esac

echo "== Build simulator app (patched copy inside clone; boot AFTER build) =="
BUILD_DIR="$ROOT/ios26-sim-build-copy"
rm -rf "$BUILD_DIR"; mkdir -p "$BUILD_DIR"
# Pinned code, Duo iter12 style: fetch the exact commit and archive
# it; no fallback to the branch tree (that could be a newer build).
if git fetch --depth 1 origin "$PIN_SHA" >> "$ART/fetch-pinned.log" 2>&1 \
   && git archive FETCH_HEAD | tar -x -C "$BUILD_DIR"; then
  log "code_source=pinned $(git rev-parse FETCH_HEAD)"
else
  log "FAIL fetch pinned $PIN_BUILD commit $PIN_SHA failed; stopping (no fallback build)"
  tail -n 20 "$ART/fetch-pinned.log" >> "$SUMMARY" || true
  ls -la "$ART"; cat "$SUMMARY"; exit 10
fi
grep -A1 MetroTrainBuild "$BUILD_DIR/app/Info.plist" | tail -1 >> "$SUMMARY" || true
if ! grep -q "$PIN_BUILD" "$BUILD_DIR/app/Info.plist"; then
  log "FAIL pinned code is not $PIN_BUILD (Info.plist MetroTrainBuild mismatch); stopping"
  ls -la "$ART"; cat "$SUMMARY"; exit 10
fi
log "version_pinned=$PIN_BUILD verified in Info.plist"
# Privacy consent version from source (verified 2026-12-08 at
# C10 PrivacyGate.swift:23; re-extract here so a source change
# is caught, not assumed).
PRIVACY_VERSION=$(grep -o 'policyVersion = "[^"]*"' "$BUILD_DIR/app/PrivacyGate.swift" 2>/dev/null \
  | head -1 | sed 's/.*"\([^"]*\)"/\1/')
if [ -z "$PRIVACY_VERSION" ]; then
  PRIVACY_VERSION="2026-12-08"
  log "WARN privacy policyVersion not found in PrivacyGate.swift; using fallback $PRIVACY_VERSION"
else
  log "privacy_policy_version_from_source=$PRIVACY_VERSION"
fi
cd "$BUILD_DIR"
# Simulator patch: SDK, target triples, Info.plist platform specs.
# Compile target raised to iOS 16.4 in the simulator copy ONLY:
# app/TransferView.swift:2847 uses scrollBounceBehavior(_:axes:),
# available iOS 16.4+, and run #1 (2026-12-19) failed compiling the
# simulator copy at the shipped iOS 16.0 target with exactly that
# availability error. The shipped/device target on native-26h is
# untouched; this only lets the simulator copy compile so it can
# run on the iOS 26.x runtime.
log "build_sh_iphoneos_refs_before=$(grep -c iphoneos build.sh || true)"
sed -i '' \
  -e 's/-sdk iphoneos/-sdk iphonesimulator/g' \
  -e 's/--sdk iphoneos/--sdk iphonesimulator/g' \
  -e 's/arm64-apple-ios16\.0/arm64-apple-ios16.4-simulator/g' \
  -e 's/arm64-apple-ios16\.1/arm64-apple-ios16.4-simulator/g' \
  -e 's/IPHONEOS_DEPLOYMENT_TARGET=16\.[01]/IPHONEOS_DEPLOYMENT_TARGET=16.4/g' \
  -e 's/IPHONEOS_DEPLOYMENT_TARGET = 16\.[01]/IPHONEOS_DEPLOYMENT_TARGET = 16.4/g' \
  -e 's/"iphoneos", \["iPhoneOS"\]/"iphonesimulator", ["iPhoneSimulator"]/g' \
  -e 's/--platform iphoneos/--platform iphonesimulator/g' \
  build.sh
log "simulator_compile_target=arm64-apple-ios16.4-simulator (raised from 16.0/16.1, simulator copy only; scrollBounceBehavior needs 16.4, run #1)"
log "build_sh_iphoneos_refs_after=$(grep -c iphoneos build.sh || true) (comments ok)"
# App Intents metadata strict checks -> warnings (simulator copy only).
python3 - <<'PY' >> "$SUMMARY" 2>&1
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
    print("simulator patch appintents applied x%d: %s" % (n, pat[:60]))
lines = src.split("\n")
patched = 0
for i, line in enumerate(lines):
    if "exit 1" in line and ("extract.actionsdata" in line or "autoShortcuts" in line):
        lines[i] = line.replace("exit 1", "true")
        patched += 1
print("simulator inline metadata checks downgraded x%d" % patched)
open('build.sh', 'w').write("\n".join(lines))
PY
# Skip What's New / welcome pages so shots land on real pages.
sed -i '' 's/reportWhatsNew() {/reportWhatsNew() { return; \/\/ simulator-screenshots/' \
  web/template.html web/offline/index.html 2>/dev/null || true
log "reportWhatsNew_patch_hits=$(grep -c simulator-screenshots web/template.html web/offline/index.html 2>/dev/null | tr '\n' ' ')"
# Simulator-only page mechanisms (Duo core batch, anchors verified
# present in C40 source 6a4ae09, re-verified verbatim
# 2026-12-20: tab-host anchor x1, metro-payment sim-clock
# anchor x1, showPartialGlassPage x1, timetable state/nav
# anchors x1 each, privacy 2026-12-08): tab/sim-time/glass
# deep-link hosts,
# metro-sim-clock departTime pin, notification-prompt suppression.
# The glass host calls the real showPartialGlassPage() (see header:
# natural first-install flow needs taps simctl cannot do, and the
# reportWhatsNew-off patch bypasses welcome -> glass).
# Every patch records its hit count; a 0-hit patch means the pages
# depending on it are marked unshot below, never faked.
python3 - <<'PYEOF' >> "$SUMMARY" 2>&1
import glob
flags = {}
ad = open('app/AppDelegate.swift').read()
a4 = '''        default:
            break
        }
    }

    override func observeValue'''
b4 = '''        case "glass":
            whatsNewShowing = true
            showPartialGlassPage()
        case "tab":
            setWebTab(index: Int(q("index") ?? "0") ?? 0)
        case "empty-search":
            setWebTab(index: 0)
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
                self?.transferStore?.fromQuery = ""
                self?.transferStore?.toQuery = ""
                self?.transferStore?.fromStation = nil
                self?.transferStore?.toStation = nil
                self?.transferStore?.doSearch()
            }
        case "sim-time":
            setWebTab(index: 0)
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
                self?.presentSearchConditions(current: nil)
            }
        default:
            break
        }
    }

    override func observeValue'''
n = ad.count(a4)
print("sim patch tab/time/glass hosts x%d" % n)
flags['tab_host'] = n
flags['glass'] = n if 'func showPartialGlassPage()' in ad else 0
print("sim patch glass host x%d (showPartialGlassPage present=%s)" % (flags['glass'], 'func showPartialGlassPage()' in ad))
ad = ad.replace(a4, b4, 1)
open('app/AppDelegate.swift', 'w').write(ad)

tv = open('app/TransferView.swift').read()
a7 = '''        if let p = UserDefaults.standard.string(forKey: "metro-payment"),'''
b7 = '''        if let simClock = UserDefaults.standard.string(forKey: "metro-sim-clock"), !simClock.isEmpty {
            departTime = simClock
        }
''' + a7
n = tv.count(a7)
print("sim patch sim-clock x%d" % n)
flags['sim_clock'] = n
tv = tv.replace(a7, b7, 1)
open('app/TransferView.swift', 'w').write(tv)

# 09-timetable: auto-push StationsFullDayTimetableView from
# station detail when sim-shot-timetable is set (anchors
# verified x1 each in C10 source; both must hit).
sv = open('app/StationsSearchView.swift').read()
a9 = '    @State private var widgetStationSet = false'
b9 = a9 + '''
    // simulator-screenshots: 09-timetable auto-push.
    @State private var simShowTimetable = false
    private var simTimetableTarget: (lineKey: String, dir: String)? {
        let lines = displayedLines.filter { engine.hasFullTimetable(line: $0.key) }
        let ordered = lines.sorted { a, b in
            let a2 = a.name.contains("2号线") || a.key == "2"
            let b2 = b.name.contains("2号线") || b.key == "2"
            return a2 && !b2
        }
        for ln in ordered {
            let dirs = engine.dirsFor(station: station, line: ln.key)
            if let first = dirs.first(where: { d in
                engine.fullDayTable(station: station, line: ln.key, dir: d.dir, weekend: false) != nil
                    || engine.fullDayTable(station: station, line: ln.key, dir: d.dir, weekend: true) != nil
            }) ?? dirs.first {
                return (ln.key, first.dir)
            }
        }
        return nil
    }'''
n9a = sv.count(a9)
print("sim patch timetable state anchor x%d" % n9a)
sv = sv.replace(a9, b9, 1)
a9b = '        .onChange(of: station) { _ in featuredExpanded = false }'
b9b = a9b + '''
        .navigationDestination(isPresented: $simShowTimetable) {
            if let target = simTimetableTarget {
                StationsFullDayTimetableView(translate: { store.t($0, $1) },
                                             engine: engine,
                                             station: station,
                                             lineKey: target.lineKey,
                                             dirName: target.dir,
                                             now: Date())
            }
        }
        .onAppear {
            if UserDefaults.standard.bool(forKey: "sim-shot-timetable") {
                DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                    simShowTimetable = true
                }
            }
        }'''
n9b = sv.count(a9b)
print("sim patch timetable nav anchor x%d" % n9b)
sv = sv.replace(a9b, b9b, 1)
flags['timetable'] = 1 if (n9a == 1 and n9b == 1) else 0
print("sim patch timetable x%d" % flags['timetable'])
open('app/StationsSearchView.swift', 'w').write(sv)

notif = 0
for fn in glob.glob('app/*.swift'):
    t = open(fn).read(); o = t
    t = t.replace('center.requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }',
                  '/* simulator: notif prompt suppressed */')
    t = t.replace('center.requestAuthorization(options: [.alert, .sound, .badge]) { [weak self] granted, _ in',
                  'DispatchQueue.main.async { [weak self] in let granted = true; _ = granted;')
    if t != o:
        notif += 1
        print('sim patch notif-prompt', fn)
        open(fn, 'w').write(t)
print("sim patch notif-prompt files x%d" % notif)
flags['notif'] = notif
with open('.sim-patch-flags', 'w') as f:
    for k, v in flags.items():
        f.write("%s=%d\n" % (k, v))
PYEOF
TAB_HOST_OK=$(grep -c '^tab_host=[1-9]' "$BUILD_DIR/.sim-patch-flags" 2>/dev/null || echo 0)
SIM_CLOCK_OK=$(grep -c '^sim_clock=[1-9]' "$BUILD_DIR/.sim-patch-flags" 2>/dev/null || echo 0)
GLASS_OK=$(grep -c '^glass=[1-9]' "$BUILD_DIR/.sim-patch-flags" 2>/dev/null || echo 0)
TIMETABLE_OK=$(grep -c '^timetable=[1-9]' "$BUILD_DIR/.sim-patch-flags" 2>/dev/null || echo 0)
log "sim_patch_flags tab_host_ok=$TAB_HOST_OK sim_clock_ok=$SIM_CLOCK_OK glass_ok=$GLASS_OK timetable_ok=$TIMETABLE_OK"
if run_to 2700 "build.sh" bash build.sh > "$ART/build.log" 2>&1; then
  log "simulator_build=ok"
else
  log "FAIL simulator_build (see build.log tail)"
  tail -n 80 "$ART/build.log" >> "$SUMMARY" || true
  ls -la "$ART"; cat "$SUMMARY"; exit 5
fi
tail -n 20 "$ART/build.log" >> "$SUMMARY" || true
cd "$ROOT"

echo "== Boot iPhone 16 Pro Max / iOS $RUNTIME_VERSION (after build) =="
UDID=$(xcrun simctl create "iPhone-16-Pro-Max-iOS26-QA" "$DEVICE_TYPE" "$RUNTIME") || {
  log "FAIL simctl create device=$DEVICE_TYPE runtime=$RUNTIME"; exit 6; }
log "udid=$UDID"
boot_poll() { # boot_poll <label> <cap-sec> : bright shot + stable SpringBoard PID
  # Run #4: a Shutdown device is re-booted immediately (run #3
  # polled a Shutdown device for the full cap); screenshot
  # timeout 60s (25s too tight on a slow runner).
  local label="$1" cap="$2" start elapsed sb_pid sb_prev="" stats is_boot state reboots=0
  start=$(date +%s)
  while :; do
    elapsed=$(( $(date +%s) - start ))
    state=$(xcrun simctl list devices | grep "$UDID" | head -1)
    case "$state" in
      *"(Shutdown)"*)
        if [ "$elapsed" -ge "$cap" ]; then
          log "FAIL home screen not reached label=$label after ${elapsed}s (device still Shutdown, reboots=$reboots)"
          return 1
        fi
        reboots=$((reboots + 1))
        log "boot_poll $label elapsed=${elapsed}s device Shutdown; re-booting (attempt $reboots) state=$state"
        boot_device "poll-$label-reboot$reboots" || true
        sb_prev=""
        sleep 10
        continue
        ;;
    esac
    if SIMCTL_TO=60 xcrun simctl io "$UDID" screenshot --mask=black "$ART/boot-poll-$label.png" 2>"$ART/shot-$label.err"; then
      stats=$(is_boot_or_black "$ART/boot-poll-$label.png" 2>/dev/null); is_boot=$?
    else
      stats="screenshot_failed: $(head -c 200 "$ART/shot-$label.err")"; is_boot=0
    fi
    sb_pid=$(xcrun simctl spawn "$UDID" launchctl list 2>/dev/null | grep -i springboard | awk '{print $1}' | head -1)
    log "boot_poll $label elapsed=${elapsed}s $stats springboard_pid=${sb_pid:-none} state=$state"
    if [ "$is_boot" -ne 0 ] && [ -n "$sb_pid" ] && [ "$sb_pid" = "$sb_prev" ]; then
      log "home_screen_confirmed label=$label after_sec=$elapsed"
      return 0
    fi
    sb_prev="$sb_pid"
    if [ "$elapsed" -ge "$cap" ]; then
      log "FAIL home screen not reached label=$label after ${elapsed}s reboots=$reboots"
      return 1
    fi
    sleep 10
  done
}
ensure_booted() { # ensure_booted <label>: boot + poll 300s; on
  # failure delete + recreate once (same type+runtime), boot +
  # poll again; only then FAIL, with evidence. Run #4: the boot
  # phase gets the same self-healing the page phase had.
  local label="$1"
  boot_device "$label" || true
  if boot_poll "$label" 300; then return 0; fi
  log "WARN ensure_booted label=$label first device did not reach home in 300s; deleting + recreating once"
  xcrun simctl list devices | grep "$UDID" >> "$SUMMARY" || true
  shutdown_device "$label-recreate" || true
  xcrun simctl delete "$UDID" >> "$ART/boot.log" 2>&1 || true
  local new_udid
  new_udid=$(xcrun simctl create "iPhone-16-Pro-Max-iOS26-QA-$label-retry" "$DEVICE_TYPE" "$RUNTIME") || {
    log "FAIL ensure_booted label=$label recreate create_failed"
    tail -n 20 "$ART/boot.log" >> "$SUMMARY" || true
    return 1
  }
  UDID="$new_udid"
  log "ensure_booted label=$label recreated udid=$UDID"
  boot_device "$label-retry" || true
  if boot_poll "$label-retry" 300; then return 0; fi
  log "FAIL ensure_booted label=$label recreated device also did not reach home in 300s"
  xcrun simctl list devices | grep "$UDID" >> "$SUMMARY" || true
  tail -n 20 "$ART/boot.log" >> "$SUMMARY" || true
  return 1
}
: > "$ART/boot.log"
ensure_booted first || { ls -la "$ART"; cat "$SUMMARY"; exit 6; }
shot 00-simulator-home

echo "== Simplified Chinese (no restart), light, status bar 9:41 =="
# Run #4: NO whole-simulator restart for language (run #3 died
# there). Defaults + SpringBoard kickstart only, then confirm
# home again (boot_poll re-boots a Shutdown device itself).
apply_zh_hans first
boot_poll zh 180 || { ls -la "$ART"; cat "$SUMMARY"; exit 6; }
xcrun simctl ui "$UDID" appearance light || true
pin_status_bar() {
  xcrun simctl status_bar "$UDID" override \
    --time "9:41" --batteryState charged --batteryLevel 100 \
    --wifiBars 3 --cellularBars 4 >/dev/null 2>&1 \
    || log "WARN status_bar override failed"
}
pin_status_bar
sleep 5; shot 00-simulator-home-zh

APP="$BUILD_DIR/build/Payload/Subway Tools.app"
if [ ! -d "$APP" ]; then log "FAIL app bundle missing: $APP"; exit 7; fi
# Main app only for screenshots; extensions/Watch are device-oriented.
rm -rf "$APP/PlugIns" "$APP/Watch"
log "skipped_extensions=PlugIns,Watch (main app only)"
python3 - "$APP/Info.plist" <<'PYEOF' >> "$SUMMARY" 2>&1
import plistlib, sys
path = sys.argv[1]
d = plistlib.load(open(path, 'rb'))
d['CFBundleSupportedPlatforms'] = ['iPhoneSimulator']
d['DTPlatformName'] = 'iphonesimulator'
# Match the simulator copy's raised 16.4 compile target (see the
# build.sh patch above; scrollBounceBehavior needs iOS 16.4, run #1).
# Simulator bundle only; the shipped Info.plist is untouched.
_min = str(d.get('MinimumOSVersion', '0'))
try:
    _parts = tuple(int(p) for p in _min.split('.'))
except ValueError:
    _parts = (0,)
if _parts < (16, 4):
    d['MinimumOSVersion'] = '16.4'
    print('minimum_os raised in simulator bundle:', _min, '-> 16.4')
plistlib.dump(d, open(path, 'wb'))
d2 = plistlib.load(open(path, 'rb'))
assert d2['CFBundleIdentifier'] == 'com.SubwayLite.Au', d2.get('CFBundleIdentifier')
assert d2['CFBundleSupportedPlatforms'] == ['iPhoneSimulator']
print('plist patched ok:', d2['CFBundleIdentifier'], d2['CFBundleSupportedPlatforms'])
print('version:', d2.get('CFBundleShortVersionString'), d2.get('CFBundleVersion'),
      'train:', d2.get('MetroTrainBuild'))
print('minimum_os:', d2.get('MinimumOSVersion'))
PYEOF
codesign -f -s - --entitlements "$BUILD_DIR/app/SubwayTools.entitlements" "$APP" || {
  log "FAIL codesign app bundle"; exit 8; }
log "codesign=ok (ad-hoc, simulator copy)"
APP_READY=1

echo "== Install + first launch (privacy/welcome as shipped) =="
xcrun simctl privacy "$UDID" grant all "$APP_ID" 2>/dev/null || true
if SIMCTL_TO=300 xcrun simctl install "$UDID" "$APP" 2>&1 | tee "$ART/install.log"; then
  log "install=ok"
else
  log "FAIL install (see install.log)"; ls -la "$ART"; cat "$SUMMARY"; exit 9
fi
xcrun simctl privacy "$UDID" grant all "$APP_ID" || true
# Beijing location so nearby-station UI has something real to show.
xcrun simctl location "$UDID" set 39.9401,116.3556 2>/dev/null || \
  log "WARN simctl location set failed"
log "location_set=39.9401,116.3556 (Beijing)"
if ! xcrun simctl launch "$UDID" "$APP_ID" 2>&1 | tee "$ART/launch.log"; then
  log "FAIL launch (see launch.log)"
  shot 01-first-launch-failed
  ls -la "$ART"; cat "$SUMMARY"; exit 10
fi
sleep 12; pin_status_bar; shot 01-first-launch
sleep 10; shot 01-first-launch-22s

echo "== Seed consent (test setup only) + relaunch to home =="
ensure_healthy 02-home-ride || true
xcrun simctl terminate "$UDID" "$APP_ID" 2>/dev/null || true
xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-privacyPolicyVersion "$PRIVACY_VERSION" \
  && { CONSENT_SEEDED=1; log "seeded_privacy_consent=$PRIVACY_VERSION"; } \
  || log "WARN seeding consent failed"
xcrun simctl launch "$UDID" "$APP_ID" 2>&1 | tee -a "$ART/launch.log"
sleep 15; pin_status_bar; shot 02-home-ride

deeplink_once() { # deeplink_once <name> <url> <wait-sec>
  log "deeplink $1 $2"
  xcrun simctl terminate "$UDID" "$APP_ID" 2>/dev/null || true
  xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-pending-deeplink "$2" \
    || log "WARN pending-deeplink write failed for $1"
  xcrun simctl launch "$UDID" "$APP_ID" >> "$ART/launch.log" 2>&1 \
    || log "WARN relaunch failed for $1"
  sleep "${3:-12}"
  pin_status_bar
  shot "$1"
}
deeplink() { # deeplink <name> <url> <wait-sec>: health-check first;
  # on disconnect heal and retry the current page once.
  ensure_healthy "$1" || return 0
  if deeplink_once "$1" "$2" "${3:-12}"; then return 0; fi
  if health_check; then
    log "page_unshot $1 (shot failed but simulator healthy; not faked)"
    return 0
  fi
  log "disconnect_detected page=$1; healing then retrying page once"
  if heal_simulator "after_$1"; then
    # Heal relaunched the app; re-apply this page's deeplink.
    if [ "$1" = "08-route-xizhimen-guomao" ] && [ "$SIM_CLOCK_OK" = "1" ]; then
      xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-sim-clock -string "10:00" || true
    fi
    if [ "$1" = "09-timetable" ]; then
      xcrun simctl spawn "$UDID" defaults write "$APP_ID" sim-shot-timetable -bool true || true
    fi
    if [ "$1" = "10-construction-map" ]; then
      write_construction_defaults || true
    fi
    deeplink_once "$1" "$2" "${3:-12}" \
      || log "page_unshot $1 (retry after heal still failed; not faked)"
  else
    log "page_unshot $1 (heal failed/exhausted; not faked)"
  fi
  return 0
}
urlenc() { python3 -c "import sys,urllib.parse;print(urllib.parse.quote(sys.argv[1]))" "$1"; }
tab_page() { # tab_page <name> <index> <wait> : needs tab-host sim patch
  if [ "$TAB_HOST_OK" != "1" ]; then
    log "page_unshot $1 (tab-host sim patch missed on $PIN_BUILD source; not faked)"
    return 0
  fi
  deeplink "$1" "subwaymotion://tab?index=$2" "${3:-12}"
}

echo "== 01b: iOS 26 partial Liquid Glass offer page (forced) =="
# Real showPartialGlassPage() via sim-only deeplink host; natural
# flow (privacy -> welcome -> glass) needs taps and is bypassed
# by the reportWhatsNew-off patch, so this verifies rendering
# on iOS 26 only, not the first-install sequence.
if [ "$GLASS_OK" = "1" ]; then
  deeplink 01b-glass-off "subwaymotion://glass" 12
else
  log "page_unshot 01b-glass-off (glass sim patch missed on $PIN_BUILD source; not faked)"
fi

echo "== Core pages =="
tab_page 03-station-search 2 12
deeplink 04-line-map "subwaymotion://line-map" 14
tab_page 05-memo 3 12
tab_page 06-settings 4 12
deeplink 07-station-detail-xizhimen "subwaymotion://first-train?station=$(urlenc 西直门)" 14
# Route page: pin departTime to operating hours (Duo run #19: after
# last train the route page is empty). Record the real local time.
log "route_shot_local_time_shanghai=$(TZ=Asia/Shanghai date '+%Y-%m-%d %H:%M:%S %Z')"
if [ "$SIM_CLOCK_OK" = "1" ]; then
  xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-sim-clock -string "10:00" \
    && log "sim_clock=10:00 (departTime pinned in sim copy)" \
    || log "WARN metro-sim-clock write failed"
else
  log "WARN sim-clock patch missed; route page judged at real local time above"
fi
deeplink 08-route-xizhimen-guomao "subwaymotion://route?from=$(urlenc 西直门)&to=$(urlenc 国贸)" 18
xcrun simctl spawn "$UDID" defaults delete "$APP_ID" metro-sim-clock 2>/dev/null || true
xcrun simctl spawn "$UDID" defaults delete "$APP_ID" metro-pending-deeplink 2>/dev/null || true

echo "== 09: timetable page (minute-circle glass on iOS 26) =="
# Actual page: 西直门 station full-day timetable
# (StationsFullDayTimetableView), auto-pushed from 西直门
# detail by the sim patch, preferring 2号线 + first direction
# with a full-day table (same choice as the detail 时刻表
# button). The shipped timetable host only opens a line's
# station list, so it is NOT used here. Original PNG,
# uncompressed (shot() never recompresses).
if [ "$TIMETABLE_OK" = "1" ]; then
  if ensure_healthy 09-timetable; then
    xcrun simctl spawn "$UDID" defaults write "$APP_ID" sim-shot-timetable -bool true \
      && log "page 09-timetable = 西直门站全日时刻表 StationsFullDayTimetableView (prefer 2号线, first full-table direction; auto-push sim patch; original PNG uncompressed)" \
      || log "WARN sim-shot-timetable write failed"
    deeplink 09-timetable "subwaymotion://first-train?station=$(urlenc 西直门)" 18
    xcrun simctl spawn "$UDID" defaults delete "$APP_ID" sim-shot-timetable 2>/dev/null || true
    xcrun simctl spawn "$UDID" defaults delete "$APP_ID" metro-pending-deeplink 2>/dev/null || true
  fi
else
  log "page_unshot 09-timetable (timetable sim patch missed on $PIN_BUILD source; not faked with the line station list)"
fi

echo "== 10: construction map （建设地图， C39/C40 48-city) =="
# Mechanism (C40 source 6a4ae09, verified 2026-12-20):
# metro-plan-search=true （建设图检索； SettingsStore reads it
# at init, AppDelegate planSearchOn falls back to it) +
# metro-map-geo=true + metro-map-plangeo=true +
# metro-map-dec2026=false; mapGeoMode/mapPlanGeoMode are
# read from defaults when the VC is created, so the
# deeplink relaunch picks them up, and entering the map tab
# (index 1) presents the native MapKit map in planmap mode
# (currentMapType() == "planmap"). Beijing default city.
# Audit: must show MapKit basemap + construction lines/pins,
# NOT the schematic line map -- do not pass a line-map shot.
write_construction_defaults() {
  xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-plan-search -bool true || return 1
  xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-map-geo -bool true || return 1
  xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-map-plangeo -bool true || return 1
  xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-map-dec2026 -bool false || return 1
}
if [ "$TAB_HOST_OK" = "1" ]; then
  if ensure_healthy 10-construction-map; then
    if write_construction_defaults; then
      log "page 10-construction-map = 北京建设地图 planmap (defaults metro-plan-search/map-geo/map-plangeo=true, dec2026=false; map tab via tab host; MapKit tiles may need network)"
      deeplink 10-construction-map "subwaymotion://tab?index=1" 22
    else
      log "page_unshot 10-construction-map (construction defaults write failed; not faked with the line map)"
    fi
    xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-map-plangeo -bool false 2>/dev/null || true
    xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-map-geo -bool false 2>/dev/null || true
    xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-plan-search -bool false 2>/dev/null || true
    xcrun simctl spawn "$UDID" defaults delete "$APP_ID" metro-pending-deeplink 2>/dev/null || true
  fi
else
  log "page_unshot 10-construction-map (tab-host sim patch missed on $PIN_BUILD source; not faked with the line map)"
fi

# Run #6/#7: empty origin+destination tap Search (user iOS26 crash
# report 2026-12-21 23:15 screenshot) via sim-only empty-search host
# calling the real TransferStore.doSearch() with both ends empty.
if [ "$TAB_HOST_OK" = "1" ]; then
  if ensure_healthy 11-empty-search; then
    log "page 11-empty-search = empty endpoints doSearch (crash repro)"
    deeplink 11-empty-search "subwaymotion://empty-search" 12
  fi
else
  log "page_unshot 11-empty-search (tab-host sim patch missed)"
fi

if health_check; then
  xcrun simctl spawn "$UDID" launchctl list 2>/dev/null | grep -i -E "subway|SubwayLite" >> "$SUMMARY" \
    || log "WARN app process not found at end with simulator healthy (possible crash on iOS $RUNTIME_VERSION)"
else
  log "WARN simulator connection lost at end (heals_used=$HEAL_COUNT); app crash NOT established"
fi

# Run #6 crash evidence: collect any .ips/.crash for the app
# from runner + simulator diagnostic dirs into artifacts.
mkdir -p "$ART/crash-reports"
find "$HOME/Library/Logs/DiagnosticReports" "$HOME/Library/Developer/CoreSimulator/Devices" -maxdepth 6 \( -iname "*Subway*" -o -iname "*轻地铁*" \) \( -name "*.ips" -o -name "*.crash" \) -exec cp {} "$ART/crash-reports/" \; 2>/dev/null || true
CRASH_N=$(ls "$ART/crash-reports" 2>/dev/null | wc -l | tr -d ' ')
log "crash_reports_collected=$CRASH_N"
ls "$ART/crash-reports" >> "$SUMMARY" 2>/dev/null || true
log "heals_used=$HEAL_COUNT/$HEAL_MAX"
echo "== Shot sizes =="
for f in "$ART"/*.png; do
  [ -f "$f" ] || continue
  w=$(sips -g pixelWidth  "$f" | awk '/pixelWidth/  {print $2}')
  h=$(sips -g pixelHeight "$f" | awk '/pixelHeight/ {print $2}')
  log "size $(basename "$f") ${w}x${h}"
done
log "elapsed_total_sec=$(( $(date +%s) - SCRIPT_START ))"
ls -la "$ART"
cat "$SUMMARY"
log "RESULT done device=iPhone-16-Pro-Max runtime=iOS-$RUNTIME_VERSION build=$PIN_BUILD"
