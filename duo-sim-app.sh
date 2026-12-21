#!/bin/bash
# Retry 2026-12-21: previous settings run 35 runner lost communication, no artifact.
# iPhone Duo simulator full test (26B38 code on duo-sim-test branch).
# Runs on Codemagic mac_mini_m2 / Xcode 27.2 OR GitHub Actions macOS
# runner with Xcode 27.3 (user 2026-12-17: Codemagic minutes exhausted,
# try GitHub route). Branch duo-sim-test only.
# GitHub adaptations: pick newest Xcode >= 27.1 (prefer 27.3), download
# iOS simulator runtime if no Duo-capable runtime is preinstalled,
# system language zh-Hans, ALL extensions kept (PlugIns + Watch,
# user 2026-12-17), Live Activity / Dynamic Island outer screenshots.
# Fixes vs B10 run (Codemagic Duo build #2, c1e058a):
#  1. Boot false-positive: launchctl grep springboard hit at t=0 while
#     the screen was still the Apple-logo boot image. Now: boot starts,
#     the simulator build runs while it boots (>=3 min before any
#     judgement), then we poll screenshots and only proceed when the
#     outer screen is no longer the (near-black) boot image AND
#     SpringBoard PID is present. (GitHub run #3: build took >1800s,
#     first poll was already home screen but past the cap; requiring
#     two stable polls let the timeout false-FAIL. Single bright poll
#     + PID now confirms, judged before the timeout check.)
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

# --- anti-hang (run5 stuck 2.5h; user 2026-12-17 cancel + slim rerun) ---
export TZ=Asia/Shanghai
export SIMCTL_CHILD_TZ=Asia/Shanghai
SCRIPT_START=$(date +%s)
DEADLINE=$((SCRIPT_START + 3300))  # 55 min soft deadline
run_to() { # run_to <sec> <label> <cmd...>: hard timeout, log+continue
  local sec="$1" label="$2"; shift 2
  "$@" & local pid=$!
  ( sleep "$sec"; pkill -9 -P "$pid" 2>/dev/null; kill -9 "$pid" 2>/dev/null ) >/dev/null 2>&1 & local watcher=$!
  wait "$pid" 2>/dev/null; local rc=$?
  pkill -9 -P "$watcher" 2>/dev/null; kill -9 "$watcher" 2>/dev/null; wait "$watcher" 2>/dev/null
  if [ "$rc" -ge 128 ]; then log "WARN timeout/killed (${sec}s): $label"; return 124; fi
  return "$rc"
}
# Every simctl call capped (default 60s; SIMCTL_TO overrides, e.g. install).
xcrun() { run_to "${SIMCTL_TO:-60}" "xcrun $*" command xcrun "$@"; }
past_deadline() { [ "$(date +%s)" -ge "$DEADLINE" ]; }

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
# GitHub xcode-27 image: prefer Xcode 27.3, else newest 27.x >= 27.1
# (Duo device type exists from Xcode 27.1). Codemagic: 27.2 default.
for CAND in /Applications/Xcode_27.3.app /Applications/Xcode-27.3.app \
            /Applications/Xcode_27.2.app /Applications/Xcode-27.2.app \
            /Applications/Xcode_27.1.app /Applications/Xcode-27.1.app; do
  if [ -d "$CAND" ]; then
    export DEVELOPER_DIR="$CAND/Contents/Developer"
    log "xcode_selected=$CAND"
    break
  fi
done
xcodebuild -version
xcodebuild -version >> "$SUMMARY" 2>&1 || true
df -h / | tail -1 >> "$SUMMARY" || true
git log -1 --oneline >> "$SUMMARY" 2>/dev/null || true
log "branch_head=$(git rev-parse --short HEAD 2>/dev/null || echo unknown)"

echo "== Pick Duo runtime =="
pick_runtime() {
  xcrun simctl list runtimes -j > "$ART/runtimes.json"
  python3 - "$ART/runtimes.json" <<'PY'
import json, sys
d = json.load(open(sys.argv[1]))
for r in d.get("runtimes", []):
    types = [t.get("identifier", "") for t in r.get("supportedDeviceTypes", [])]
    if any("iPhone-Duo" in t for t in types) and r.get("isAvailable", True):
        print(r["identifier"]); break
PY
}
RUNTIME=$(pick_runtime)
if [ -z "$RUNTIME" ]; then
  # GitHub runner may not preinstall the Duo runtime. Download the iOS
  # simulator runtime matching this Xcode (large, ~8 GB; job timeout
  # must cover it), then re-check. This is the GitHub route's biggest
  # unknown: the stock iOS runtime may still lack Duo support.
  log "no Duo-capable runtime preinstalled; trying xcodebuild -downloadPlatform iOS"
  run_to 900 "downloadPlatform" xcodebuild -downloadPlatform iOS > "$ART/runtime-download.log" 2>&1 \
    && log "runtime_download=ok" || log "WARN runtime download failed (see runtime-download.log)"
  tail -n 20 "$ART/runtime-download.log" || true
  RUNTIME=$(pick_runtime)
fi
if [ -z "$RUNTIME" ]; then
  log "FAIL no Duo-capable runtime even after download attempt"
  xcrun simctl list runtimes >> "$SUMMARY" 2>&1 || true
  exit 2
fi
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
# iter12: test latest pushed native-26h code without merging it into
# duo-sim-test (snapshot pushes made the branches conflict). Fetch
# native-26h and archive it into the build copy; fall back to the
# duo-sim-test tree only if the fetch fails (logged, version noted).
PIN_SHA=6fe17c61f0d1051ff898efe2f058db1ccadc715e
if git fetch --depth 1 origin "$PIN_SHA" >> "$ART/fetch-native.log" 2>&1 \
   && git archive FETCH_HEAD | tar -x -C "$BUILD_DIR"; then
  log "code_source=native-26h $(git rev-parse --short FETCH_HEAD) pinned=26C41"
  grep -A1 MetroTrainBuild "$BUILD_DIR/app/Info.plist" | tail -1 >> "$SUMMARY" || true
  if ! grep -q "26C41" "$BUILD_DIR/app/Info.plist"; then
    log "FAIL pinned code is not 26C41; stopping, not testing another build as C34"
    exit 10
  fi
  log "version_pinned=26C41 verified in Info.plist"
else
  log "FAIL fetch pinned C34 commit failed; stopping (no fallback build)"
  exit 10
fi
if false; then
  log "WARN fetch native-26h failed; falling back to duo-sim-test tree"
  rsync -a --exclude .git --exclude build --exclude duo-artifacts \
    --exclude duo-sim-build-copy ./ "$BUILD_DIR/"
fi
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
# Simulator-only: skip What's New / welcome pages (iPad-verified;
# run5 shots stuck on welcome page). Branch sources untouched.
sed -i '' 's/reportWhatsNew() {/reportWhatsNew() { return; \/\/ simulator-screenshots/' web/template.html web/offline/index.html 2>/dev/null || true
grep -c "simulator-screenshots" web/template.html web/offline/index.html >> "$SUMMARY" 2>/dev/null || log "WARN reportWhatsNew patch not applied"
# Simulator-only patches (run7): no deep-link host starts a trip or
# opens the city picker, so gate both on test defaults the script
# sets before relaunch. Branch sources untouched.
python3 - <<'PYEOF'
src = open('app/TransferView.swift').read()
# iter11 fix: initial-value=true never survived launch (syncFromShell
# -> cityDidChange resets cityPickerOpen=false, and the stale
# metro-pending-deeplink re-ran route search -> resultsOpen won the
# secondary pane; runs 7/8/12 city shots showed route results).
# Open it delayed from init instead, clearing competing pages.
a = """        if let p = UserDefaults.standard.string(forKey: "metro-payment"),
           ["card", "cash", "applepay"].contains(p) {
            payMethod = p
        }
    }"""
b = a[:-5] + """        if UserDefaults.standard.bool(forKey: "metro-sim-city-picker") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [weak self] in
                guard let self = self else { return }
                self.resultsOpen = false
                self.detailOpen = false
                self.meetingOpen = false
                self.cityPickerOpen = true
                UserDefaults.standard.set(true, forKey: "metro-sim-city-opened")
            }
        }
    }"""
print("sim patch city-picker x%d" % src.count(a)); src = src.replace(a, b)
a2 = """        if e.resolveStation(from) != nil, e.resolveStation(to) != nil {
            doSearch()
        }"""
b2 = a2 + """
        if UserDefaults.standard.bool(forKey: "metro-sim-autostart-trip") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
                guard let self = self else { return }
                if let first = self.sortedRoutes.first { self.pickSortedRoute(first) }
                DispatchQueue.main.asyncAfter(deadline: .now() + 1) { [weak self] in
                    self?.startPageTrip()
                    UserDefaults.standard.set(self?.tripActive ?? false, forKey: "metro-sim-trip-started"); UserDefaults.standard.synchronize()
                }
            }
        }"""
print("sim patch autostart-trip x%d" % src.count(a2)); src = src.replace(a2, b2)
open('app/TransferView.swift', 'w').write(src)
# iter12: real-map shot via line-map host without stepping geo mode aside
ad=open('app/AppDelegate.swift').read()
a3='''        case "line-map":'''
b3='''        case "line-map":
            if UserDefaults.standard.bool(forKey: "metro-sim-real-map") { setWebTab(index: 1); return }'''
print("sim patch real-map x%d" % ad.count(a3)); ad=ad.replace(a3,b3,1)
open('app/AppDelegate.swift','w').write(ad)
# run7: trip start raised notification prompt blocking all later shots.
# simctl privacy has NO notifications service, so in simulator copy
# only, suppress requestAuthorization prompts (granted callback).
import glob
for fn in glob.glob('app/*.swift'):
    t=open(fn).read(); o=t
    t=t.replace('center.requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }',
                '/* simulator: notif prompt suppressed */')
    t=t.replace('center.requestAuthorization(options: [.alert, .sound, .badge]) { [weak self] granted, _ in',
                'DispatchQueue.main.async { [weak self] in let granted = true; _ = granted;')
    if t!=o: print('sim patch notif-prompt', fn); open(fn,'w').write(t)
# Core batch sim patches (iter15): tab/time deep-link hosts,
# station-picker + route-detail defaults, timetable route.
ad=open('app/AppDelegate.swift').read()
a4='''        default:
            break
        }
    }

    override func observeValue'''
b4='''        case "settings":
            let routes: [String: SettingsRoute] = [
                "city": .city, "general": .general, "location": .location,
                "privacy": .privacy, "whats-new": .whatsNew, "upcoming": .upcoming,
                "ranking": .ranking, "flow": .flow, "notice": .notice,
                "trains": .trains, "contact": .contact, "team": .team, "about": .about,
                "appearance": .appearance, "language": .language, "siri": .siri,
                "speedometer": .speedometer, "briefing": .briefing, "fare-tip": .fareTip,
                "card-face": .cardFace, "map-download": .mapDownload,
                "station-archive": .stationArchive, "traffic-function": .trafficFunction,
                "ai": .ai, "construction": .construction, "reserved": .reserved,
                "last-train-alert": .lastTrainAlert,
                "sdk-list": .sdkList, "data-sources": .dataSources,
                "copyright": .copyright, "agreement": .agreement,
            ]
            pendingSettingsRoute = q("page").flatMap { routes[$0] }
            setWebTab(index: 4)
        case "tab":
            setWebTab(index: Int(q("index") ?? "0") ?? 0)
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
print("sim patch tab/time hosts x%d" % ad.count(a4)); ad=ad.replace(a4,b4,1)
open('app/AppDelegate.swift','w').write(ad)
tv=open('app/TransferView.swift').read()
a5='''                UserDefaults.standard.set(true, forKey: "metro-sim-city-opened")
            }
        }'''
b5=a5+'''
        if let page = UserDefaults.standard.string(forKey: "metro-sim-page"),
           page == "from-picker" || page == "to-picker" {
            DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [weak self] in
                guard let self = self else { return }
                self.resultsOpen = false
                self.detailOpen = false
                self.meetingOpen = false
                self.cityPickerOpen = false
                if page == "from-picker" {
                    self.fromQuery = "西"
                    self.suggestFor = .from
                } else {
                    self.toQuery = "国"
                    self.suggestFor = .to
                }
                UserDefaults.standard.set(page, forKey: "metro-sim-page-opened")
            }
        }'''
print("sim patch station-picker x%d" % tv.count(a5)); tv=tv.replace(a5,b5,1)
# iter16: pin operating-hours clock. Script sets metro-sim-clock
# (e.g. 10:00); departTime then judges routes at that time even
# when the runner clock is after last train (run19 23:37 waste).
a7="""        if let p = UserDefaults.standard.string(forKey: "metro-payment"),"""
b7="""        if let simClock = UserDefaults.standard.string(forKey: "metro-sim-clock"), !simClock.isEmpty {
            departTime = simClock
        }
""" + a7
print("sim patch sim-clock x%d" % tv.count(a7)); tv=tv.replace(a7,b7,1)
a6='''        if UserDefaults.standard.bool(forKey: "metro-sim-autostart-trip") {'''
b6='''        if UserDefaults.standard.bool(forKey: "metro-sim-route-detail") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
                guard let self = self else { return }
                if let first = self.sortedRoutes.first { self.pickSortedRoute(first) }
                UserDefaults.standard.set(true, forKey: "metro-sim-route-detail-opened"); UserDefaults.standard.synchronize()
            }
        }
'''+a6
print("sim patch route-detail x%d" % tv.count(a6)); tv=tv.replace(a6,b6,1)
open('app/TransferView.swift','w').write(tv)
ss=open('app/StationsSearchView.swift').read()
subs=[
 ("    case station(String)\n}", "    case station(String)\n    case timetable\n}"),
 ("                if let s = store.station { p.append(.station(s)) }",
  "                if let s = store.station { p.append(.station(s)) }\n                if UserDefaults.standard.bool(forKey: \"metro-sim-timetable\"), store.station != nil { p.append(.timetable) }"),
 ("                    case .station(let s): newStation = s",
  "                    case .station(let s): newStation = s\n                    case .timetable: break"),
 ("""                case .station(let name):
                    StationsStationDetailView(engine: e, station: name)""",
  """                case .station(let name):
                    StationsStationDetailView(engine: e, station: name)
                case .timetable:
                    StationsFullDayTimetableView(translate: { store.t($0, $1) }, engine: e, station: "西直门", lineKey: "2", dirName: e.dirsFor(station: "西直门", line: "2").first?.dir ?? "", now: Date())"""),
 # iter17 (run20 group5): tiled layout (inner 4 forms) uses
 # NavigationStack WITHOUT pathBinding, secondaryPane renders
 # station detail directly, so the .timetable path entry above
 # never executes there and timetable shots stayed on detail.
 # Render the timetable as the secondary pane root instead
 # (real flow pushes it via NavigationLink inside detail).
 ("""                    if let name = store.station {
                        StationsStationDetailView(engine: e, station: name)""",
  """                    if let name = store.station {
                        if UserDefaults.standard.bool(forKey: "metro-sim-timetable") {
                            StationsFullDayTimetableView(translate: { store.t($0, $1) }, engine: e, station: "西直门", lineKey: "2", dirName: e.dirsFor(station: "西直门", line: "2").first?.dir ?? "", now: Date())
                        } else {
                            StationsStationDetailView(engine: e, station: name)
                        }"""),
]
for a,b in subs:
    print("sim patch timetable x%d: %s" % (ss.count(a), a[:40])); ss=ss.replace(a,b,1)
open('app/StationsSearchView.swift','w').write(ss)
PYEOF
echo "-- remaining iphoneos refs (comments ok) --"
grep -n "iphoneos" build.sh | head -n 20 || true
if run_to 2700 "build.sh" bash build.sh > "$ART/build.log" 2>&1; then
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
  # GitHub run #3 fix: the build runs while booting and can take
  # >1800s on the slow runner, so the FIRST poll may already be past
  # the 1800s cap with the home screen up (darkfrac=0.009 mean=131.6,
  # SpringBoard PID present). Requiring a second poll 30s later let
  # the timeout fire in the same iteration -> false FAIL. Judge the
  # screenshot FIRST: bright (not boot/black) + SpringBoard PID
  # present = home screen, single poll is enough. The 180s minimum
  # above still guards against boot-image false positives.
  if [ "$IS_BOOT" -ne 0 ] && [ -n "$SB_PID" ]; then
    HOME_AT=$ELAPSED
    log "home_screen_confirmed_after_sec=$ELAPSED (screenshot bright/not boot image, SpringBoard PID present)"
    break
  fi
  # iter4: build #6 boot flaked (SpringBoard never came up, screenshot
  # failed). Re-issue boot once mid-wait; harmless if already booting.
  if [ "$ELAPSED" -ge 600 ] && [ -z "$SB_PID" ] && [ -z "${REBOOTED:-}" ]; then
    REBOOTED=1; log "re-issuing simctl boot at ${ELAPSED}s (SpringBoard still none)"
    xcrun simctl boot "$UDID" >> "$ART/boot.log" 2>&1 || true
  fi
  SB_PID_PREV="$SB_PID"
  if [ "$ELAPSED" -ge 1500 ]; then
    log "FAIL home screen not reached after 1500s (still boot/black or SpringBoard unstable)"
    shot boot-timeout
    xcrun simctl list devices booted >> "$SUMMARY" 2>&1 || true
    exit 4
  fi
  sleep 30
done
xcrun simctl io "$UDID" enumerate > "$ART/displays.txt" 2>&1 || true
shot duo-home

echo "== System language: Simplified Chinese (user 2026-12-17) =="
xcrun simctl spawn "$UDID" defaults write NSGlobalDomain AppleLanguages -array "zh-Hans" || true
xcrun simctl spawn "$UDID" defaults write NSGlobalDomain AppleLocale -string "zh_CN" || true
xcrun simctl spawn "$UDID" defaults write "$APP_ID" AppleLanguages -array "zh-Hans" || true
log "system_language=zh-Hans/zh_CN written; restarting simulator so it takes effect (run #4: still English without restart)"
xcrun simctl shutdown "$UDID" >> "$ART/boot.log" 2>&1 || true
sleep 5
xcrun simctl boot "$UDID" >> "$ART/boot.log" 2>&1 || true
ZH_START=$(date +%s)
while :; do
  NOW=$(date +%s); ELAPSED=$((NOW - ZH_START))
  if [ "$ELAPSED" -ge 60 ]; then
    xcrun simctl io "$UDID" screenshot --display=1 --mask=black "$ART/boot-poll-outer.png" 2>/dev/null || true
    STATS=$(is_boot_or_black "$ART/boot-poll-outer.png" 2>/dev/null); IS_BOOT=$?
    SB_PID=$(xcrun simctl spawn "$UDID" launchctl list 2>/dev/null | grep -i springboard | awk '{print $1}' | head -1)
    log "zh_boot_poll elapsed=${ELAPSED}s $STATS springboard_pid=${SB_PID:-none}"
    if [ "$IS_BOOT" -ne 0 ] && [ -n "$SB_PID" ]; then
      log "home_screen_reconfirmed_after_zh_restart_sec=$ELAPSED"
      break
    fi
  fi
  if [ "$ELAPSED" -ge 900 ]; then
    log "FAIL home screen not reached after zh restart (900s)"
    shot zh-boot-timeout; exit 4
  fi
  sleep 30
done
sleep 10; shot duo-home-zh

APP="$BUILD_DIR/build/Payload/Subway Tools.app"
if [ ! -d "$APP" ]; then log "FAIL app bundle missing: $APP"; exit 6; fi
# ALL extensions kept (user 2026-12-17: PlugIns + Watch, delete none).
# Inventory them so the report states exactly what shipped.
find "$APP/PlugIns" "$APP/Watch" -maxdepth 2 \( -name "*.appex" -o -name "*.app" \) \
  -print >> "$SUMMARY" 2>/dev/null || true
# Gate, don't just log (2026-12-18 island report): the Live
# Activity UI lives in LiveActivityWidget.appex, so a bundle
# without it can never show the island/lock screen. Fail the
# run here instead of reporting extensions_kept=all blindly.
for EXT in "PlugIns/LiveActivityWidget.appex/LiveActivityWidget" \
           "PlugIns/WidgetIntents.appex/WidgetIntents" \
           "Watch/Subway Lite Watch.app/Subway Lite Watch"; do
  if [ ! -f "$APP/$EXT" ]; then
    log "FAIL embedded extension missing: $EXT (PlugIns/Watch stripped?)"
    exit 7
  fi
done
log "extensions_kept=all (LiveActivityWidget + WidgetIntents + Watch verified)"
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
plutil -extract CFBundleIdentifier raw -o - "$APP/Info.plist" | tee -a "$SUMMARY"
plutil -extract CFBundleExecutable raw -o - "$APP/Info.plist" | tee -a "$SUMMARY"
plutil -extract CFBundleSupportedPlatforms json -o - "$APP/Info.plist" | tee -a "$SUMMARY" || true
ls -la "$APP" >> "$SUMMARY"
# Patch simulator platform keys in every nested bundle too, then sign
# inside-out: Watch app, appexes (with App Group entitlements so the
# Live Activity widget can read shared data), finally the main app.
python3 - "$APP" <<'PYEOF'
import glob, os, plistlib, sys
app = sys.argv[1]
# Run #4 root cause: `plutil -extract` without `-o -` rewrote the main
# Info.plist in place, truncating it to 19 bytes -> installd
# "Missing bundle ID" even though the ID had just printed fine.
# Inventory + patch EVERY bundle (main, appexes, Watch), print
# CFBundleIdentifier/CFBundleExecutable for each, fill missing IDs.
def patch(path, platforms, dtname, fallback_id):
    d = plistlib.load(open(path, 'rb'))
    if not d.get('CFBundleIdentifier'):
        d['CFBundleIdentifier'] = fallback_id
        print('WARN filled missing CFBundleIdentifier:', path, fallback_id)
    d['CFBundleSupportedPlatforms'] = platforms
    d['DTPlatformName'] = dtname
    plistlib.dump(d, open(path, 'wb'))
    d2 = plistlib.load(open(path, 'rb'))
    exe = d2.get('CFBundleExecutable')
    exe_path = os.path.join(os.path.dirname(path), exe) if exe else ''
    print('bundle:', path, '| id=', d2.get('CFBundleIdentifier'),
          '| exe=', exe, '| exe_exists=', os.path.isfile(exe_path),
          '| platforms=', d2.get('CFBundleSupportedPlatforms'))
    return d2
patch(os.path.join(app, 'Info.plist'), ['iPhoneSimulator'], 'iphonesimulator', 'com.SubwayLite.Au')
for path in sorted(glob.glob(os.path.join(app, "PlugIns", "*.appex", "Info.plist"))):
    name = os.path.basename(os.path.dirname(path)).replace('.appex', '')
    patch(path, ['iPhoneSimulator'], 'iphonesimulator', 'com.SubwayLite.Au.' + name)
for path in sorted(glob.glob(os.path.join(app, "Watch", "*.app", "Info.plist"))):
    patch(path, ['WatchSimulator'], 'watchsimulator', 'com.SubwayLite.Au.watchkitapp')
    # nested Watch extension, if any
    for sub in sorted(glob.glob(os.path.join(os.path.dirname(path), "PlugIns", "*.appex", "Info.plist"))):
        patch(sub, ['WatchSimulator'], 'watchsimulator', 'com.SubwayLite.Au.watchkitapp.extension')
PYEOF
ENT="$BUILD_DIR/app/SubwayTools.entitlements"
for WATCHAPPEX in "$APP"/Watch/*.app/PlugIns/*.appex; do
  [ -d "$WATCHAPPEX" ] || continue
  codesign -f -s - --entitlements "$ENT" "$WATCHAPPEX" \
    && log "signed watch appex: $WATCHAPPEX" || log "WARN codesign watch appex failed: $WATCHAPPEX"
done
for WATCHAPP in "$APP"/Watch/*.app; do
  [ -d "$WATCHAPP" ] || continue
  codesign -f -s - --entitlements "$ENT" "$WATCHAPP" \
    && log "signed watch: $WATCHAPP" || log "WARN codesign watch failed: $WATCHAPP"
done
for APPEX in "$APP"/PlugIns/*.appex; do
  [ -d "$APPEX" ] || continue
  codesign -f -s - --entitlements "$ENT" "$APPEX" \
    && log "signed appex: $APPEX" || log "WARN codesign appex failed: $APPEX"
done
codesign -f -s - --entitlements "$ENT" "$APP" || {
  log "FAIL codesign app bundle"; exit 7; }
codesign --verify --deep "$APP" >> "$SUMMARY" 2>&1 \
  && log "codesign_verify_deep=ok" || log "WARN codesign verify --deep failed (see summary)"

echo "== Install + first launch (welcome / privacy) =="
xcrun simctl privacy "$UDID" grant all "$APP_ID" 2>/dev/null || true
if SIMCTL_TO=300 xcrun simctl install "$UDID" "$APP" 2>&1 | tee "$ART/install.log"; then
  log "install=ok (all extensions incl. Watch)"
else
  # Explicit, never silent: the embedded Watch app is a watchOS binary
  # and iOS simulator installd may reject the whole bundle for it.
  # Record that, drop ONLY Watch, keep every PlugIns appex, retry.
  log "WARN install with Watch failed (see install.log); retrying without Watch, PlugIns kept"
  rm -rf "$APP/Watch"
  codesign -f -s - --entitlements "$ENT" "$APP" || true
  if SIMCTL_TO=300 xcrun simctl install "$UDID" "$APP" 2>&1 | tee -a "$ART/install.log"; then
    log "install=ok_without_watch (Watch rejected by simulator installd; appexes kept)"
  else
    log "FAIL install"; exit 8
  fi
fi
xcrun simctl privacy "$UDID" grant all "$APP_ID" || true
xcrun simctl privacy "$UDID" grant notifications "$APP_ID" >> "$ART/privacy.log" 2>&1 \
  && log "notif_privacy_grant=ok" || log "notif_privacy_grant=unsupported (no notifications service; prompt suppressed in sim copy)"
# Pre-seed privacy consent BEFORE first launch so welcome/privacy
# pages never block screenshots (test setup only).
xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-privacyPolicyVersion "2026-12-08" \
  && log "preseeded_privacy_consent=2026-12-08" || log "WARN preseed consent failed"
if ! xcrun simctl launch "$UDID" "$APP_ID" 2>&1 | tee "$ART/launch.log"; then
  log "FAIL launch (see launch.log); aborting page matrix"
  shot launch-failed
  exit 9
fi
sleep 10; shot first-launch

echo "== Seed consent (test setup only) + relaunch =="
# Privacy consent version as in B14 PrivacyGate.policyVersion; seeding
# it is test setup so deep-link pages are not blocked by the consent
# card (the card itself is captured above).
xcrun simctl terminate "$UDID" "$APP_ID" 2>/dev/null || true
xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-privacyPolicyVersion "2026-12-08" \
  && log "seeded_privacy_consent=2026-12-08" || log "WARN seeding consent failed"
xcrun simctl launch "$UDID" "$APP_ID" 2>&1 | tee -a "$ART/launch.log"
sleep 10; shot main-home
xcrun simctl spawn "$UDID" launchctl list 2>/dev/null | grep -i -E "subway|SubwayLite" >> "$SUMMARY" \
  || log "WARN app process not found in launchctl list"

# == Core batch matrix (iter15, user 2026-12-18): 26C41 pinned ==
# 6 reachable forms x core items. half-landscape-split NOT reached
# in gate batch: that column is unverified, no shots faked.
# Inner-screen orient mapping is SWAPPED vs hinge names (gate
# evidence): landscape-left -> portrait picture, portrait ->
# landscape picture. Forms below use the swapped mapping and each
# form first re-shoots ride home + pixel dims before its matrix.
echo "== Settings batch: 26C41, 6 forms x 32 settings pages =="
# iter16: run19 brew install hinge hit 240s timeout, hinge never
# installed, all six forms silently stayed folded-portrait.
# Retry with longer timeout; if hinge is still missing, FAIL the
# batch instead of filling the matrix with same-posture shots.
export HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_CLEANUP=1
HINGE_OK=0
for try in 1 2 3; do
  if command -v hinge >/dev/null 2>&1; then HINGE_OK=1; break; fi
  log "hinge install attempt $try"
  run_to 600 "brew install hinge try$try" brew install artemnovichkov/tap/hinge >> "$ART/hinge-install.log" 2>&1 || log "WARN hinge install try$try failed/timeout"
done
command -v hinge >/dev/null 2>&1 && HINGE_OK=1
if [ "$HINGE_OK" != 1 ]; then
  log "FAIL hinge unavailable after 3 install attempts; aborting core matrix (no same-posture filling)"
  tail -n 40 "$ART/hinge-install.log" || true
  ls -la "$ART"; cat "$SUMMARY"; exit 10
fi
hinge --version >> "$ART/hinge.log" 2>&1 || true
log "hinge_ok=1"
# Pin operating-hours clock for route/detail/island cells: sim copy
# reads metro-sim-clock and sets departTime (see sim patch iter16).
xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-sim-clock -string "10:00" || log "WARN metro-sim-clock write failed"
log "sim_clock=10:00 (departTime pinned in sim copy; TZ=Asia/Shanghai)"
gate_dims() { sips -g pixelWidth -g pixelHeight "$1" 2>/dev/null | awk '/pixel/{printf "%s ", $2}'; }
urlenc() { python3 -c "import sys,urllib.parse;print(urllib.parse.quote(sys.argv[1]))" "$1"; }
deeplink() { # deeplink <name> <url> <wait-sec>
  xcrun simctl terminate "$UDID" "$APP_ID" 2>/dev/null || true
  xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-pending-deeplink "$2" \
    || log "WARN pending-deeplink write failed for $1"
  xcrun simctl launch "$UDID" "$APP_ID" >> "$ART/launch.log" 2>&1 \
    || log "WARN relaunch failed for $1"
  sleep "${3:-9}"
  shot "$1"
}
# iter17 (run20 group5): cold-launch route deeplink race in the
# APP (folded-portrait route-options + full-portrait island-route
# stuck on ride home, endpoints empty; other forms same script
# fine): applyDeepLinkRoute can run before the engine loads
# (sets queries, guard engine fails), then syncFromShell ->
# cityDidChange clears fromQuery/toQuery and the deeplink is
# lost. Reported as app bug; harness workaround only: warm the
# app first (engine ready), background it, then the pending
# deeplink is consumed on didBecomeActive. Route cells only.
deeplink_warm() { # deeplink_warm <name> <url> <wait-sec>
  deldef metro-pending-deeplink
  xcrun simctl terminate "$UDID" "$APP_ID" 2>/dev/null || true
  xcrun simctl launch "$UDID" "$APP_ID" >> "$ART/launch.log" 2>&1 \
    || log "WARN warm launch failed for $1"
  sleep 9
  xcrun simctl launch "$UDID" com.apple.Preferences >> "$ART/launch.log" 2>&1 || true
  sleep 3
  xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-pending-deeplink "$2" \
    || log "WARN pending-deeplink write failed for $1"
  xcrun simctl launch "$UDID" "$APP_ID" >> "$ART/launch.log" 2>&1 \
    || log "WARN warm relaunch failed for $1"
  sleep "${3:-9}"
  shot "$1"
}
# iter17 (run20 group5): full-portrait island-backgrounded was a
# blank white page (Settings never rendered; normal Settings
# shots are <=0.65 near-white, blank page 0.99). Detect + retry
# the Preferences launch once instead of shipping the blank.
is_mostly_white() { # is_mostly_white <png>: near-white frac > 0.92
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
white = total = 0
for y in range(0, h, 8):
    base = off + y * row
    for x in range(0, w, 8):
        p = base + x * bpp
        if p + 2 >= len(d):
            continue
        b, g, r = d[p], d[p+1], d[p+2]
        total += 1
        if r > 245 and g > 245 and b > 245:
            white += 1
if total == 0:
    sys.exit(1)
print("whitefrac=%.3f" % (white / total))
sys.exit(0 if white / total > 0.92 else 1)
PY
}
setdef() { xcrun simctl spawn "$UDID" defaults write "$APP_ID" "$1" $2 2>/dev/null || log "WARN setdef $1 failed"; }
deldef() { xcrun simctl spawn "$UDID" defaults delete "$APP_ID" "$1" 2>/dev/null || true; }
reset_sim_defs() {
  setdef metro-sim-autostart-trip "-bool NO"
  setdef metro-sim-route-detail "-bool NO"
  setdef metro-sim-city-picker "-bool NO"
  setdef metro-sim-real-map "-bool NO"
  setdef metro-sim-timetable "-bool NO"
  setdef metro-map-geo "-bool NO"
  deldef metro-sim-page
  deldef metro-pending-deeplink
}
FORM=""
cell() { log "cell form=$FORM item=$1"; }
core_items() {
  reset_sim_defs
  cell tab-ride;        deeplink "core-$FORM-tab-ride" "subwaymotion://tab?index=0" 9
  cell tab-map;         deeplink "core-$FORM-tab-map" "subwaymotion://line-map" 11
  cell tab-stations;    deeplink "core-$FORM-tab-stations" "subwaymotion://tab?index=2" 9
  cell tab-notes;       deeplink "core-$FORM-tab-notes" "subwaymotion://tab?index=3" 9
  cell tab-settings;    deeplink "core-$FORM-tab-settings" "subwaymotion://tab?index=4" 9
  reset_sim_defs; setdef metro-sim-page "-string from-picker"
  cell from-picker;     deeplink "core-$FORM-from-picker" "subwaymotion://tab?index=0" 11
  reset_sim_defs; setdef metro-sim-page "-string to-picker"
  cell to-picker;       deeplink "core-$FORM-to-picker" "subwaymotion://tab?index=0" 11
  reset_sim_defs
  cell query-time;      deeplink "core-$FORM-query-time" "subwaymotion://sim-time" 10
  cell route-options;   deeplink_warm "core-$FORM-route-options" "subwaymotion://route?from=$(urlenc 西直门)&to=$(urlenc 国贸)" 16
  reset_sim_defs; setdef metro-sim-route-detail "-bool YES"
  cell route-detail;    deeplink_warm "core-$FORM-route-detail" "subwaymotion://route?from=$(urlenc 西直门)&to=$(urlenc 国贸)" 16
  log "core_${FORM}_route_detail_opened=$(xcrun simctl spawn "$UDID" defaults read "$APP_ID" metro-sim-route-detail-opened 2>/dev/null || echo unread)"
  reset_sim_defs; setdef metro-sim-city-picker "-bool YES"
  cell city-picker;     deeplink "core-$FORM-city-picker" "subwaymotion://tab?index=0" 11
  reset_sim_defs
  cell station-detail;  deeplink "core-$FORM-station-detail" "subwaymotion://first-train?station=$(urlenc 西直门)" 11
  reset_sim_defs; setdef metro-map-geo "-bool YES"; setdef metro-sim-real-map "-bool YES"
  cell real-map;        deeplink "core-$FORM-real-map" "subwaymotion://line-map" 14
  reset_sim_defs
  cell line-map;        deeplink "core-$FORM-line-map" "subwaymotion://line-map" 12
  setdef metro-line-view-mode "-string diagram"
  cell tongchang;       deeplink "core-$FORM-tongchang" "subwaymotion://timetable?line=$(urlenc 2号线)" 12
  setdef metro-line-view-mode "-string list"
  reset_sim_defs; setdef metro-sim-timetable "-bool YES"
  cell timetable;       deeplink "core-$FORM-timetable" "subwaymotion://first-train?station=$(urlenc 西直门)" 12
  reset_sim_defs
  cell memo;            deeplink "core-$FORM-memo" "subwaymotion://tab?index=3" 10
  reset_sim_defs; setdef metro-sim-autostart-trip "-bool YES"
  cell island;          deeplink_warm "core-$FORM-island-route" "subwaymotion://route?from=$(urlenc 西直门)&to=$(urlenc 国贸)" 18
  log "core_${FORM}_trip_started=$(xcrun simctl spawn "$UDID" defaults read "$APP_ID" metro-sim-trip-started 2>/dev/null || echo unread) la=$(xcrun simctl spawn "$UDID" defaults read "$APP_ID" laLastResult 2>/dev/null || echo unread)"
  xcrun simctl launch "$UDID" com.apple.Preferences >> "$ART/launch.log" 2>&1 || true
  sleep 8; shot "core-$FORM-island-backgrounded"
  case "$FORM" in folded*) BG_ACTIVE="$ART/core-$FORM-island-backgrounded-outer.png" ;;
    *) BG_ACTIVE="$ART/core-$FORM-island-backgrounded-inner.png" ;; esac
  if is_mostly_white "$BG_ACTIVE" >> "$SUMMARY" 2>&1; then
    log "WARN island-backgrounded blank white ($FORM); retrying Preferences launch once"
    xcrun simctl launch "$UDID" com.apple.Preferences >> "$ART/launch.log" 2>&1 || true
    sleep 8; shot "core-$FORM-island-backgrounded"
    is_mostly_white "$BG_ACTIVE" >> "$SUMMARY" 2>&1 \
      && log "WARN island-backgrounded still blank white after retry ($FORM)" \
      || log "island-backgrounded white-retry recovered ($FORM)"
  fi
  reset_sim_defs
}
# Settings presentation confirm (gh28: 143/192 cells blank white,
# only status+tab rail; same page presented in other forms, so
# cold-launch deeplink presentation timing, not proven app bug).
# Signal calibrated on gh28 active-screen shots: non-near-white
# fraction in left 86% (tab rail excluded) blank <=0.020, presented
# >=0.153; threshold 0.06. Poll instead of fixed sleep; if still
# blank, warm re-present once (background -> pending deeplink ->
# foreground, the deeplink_warm pattern); still blank after that
# = cell_unverified in summary, never counted as app problem.
settings_content_frac() { # <png> -> prints frac, exit 0 if >=0.06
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
xmax = int(w * 0.86)
content = total = 0
for y in range(0, h, 8):
    base = off + y * row
    for x in range(0, xmax, 8):
        p = base + x * bpp
        if p + 2 >= len(d):
            continue
        b, g, r = d[p], d[p+1], d[p+2]
        total += 1
        if not (r > 245 and g > 245 and b > 245) and not (r < 10 and g < 10 and b < 10):
            content += 1
if total == 0:
    sys.exit(1)
frac = content / total
print("%.4f" % frac)
sys.exit(0 if frac >= 0.06 else 1)
PY
}
settings_poll() { # <name> <max-sec>: poll active screen; 0=content
  local name="$1" max="$2" waited=0 disp probe frac
  case "$FORM" in folded*) disp=1 ;; *) disp=3 ;; esac
  probe="$ART/.settings-probe.png"
  while :; do
    xcrun simctl io "$UDID" screenshot --display=$disp --mask=black "$probe" 2>/dev/null || true
    frac=$(settings_content_frac "$probe" 2>/dev/null); local rc=$?
    log "settings_poll $name waited=${waited}s content_frac=${frac:-unread} bytes=$(stat -f%z "$probe" 2>/dev/null || echo unread)"
    if [ "$rc" = 0 ]; then return 0; fi
    if [ "$waited" -ge "$max" ]; then return 1; fi
    sleep 3; waited=$((waited + 3))
  done
}
settings_cell() { # <name> <url>
  local name="$1" url="$2"
  xcrun simctl terminate "$UDID" "$APP_ID" 2>/dev/null || true
  xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-pending-deeplink "$url" \
    || log "WARN pending-deeplink write failed for $name"
  xcrun simctl launch "$UDID" "$APP_ID" >> "$ART/launch.log" 2>&1 \
    || log "WARN relaunch failed for $name"
  sleep 6
  if settings_poll "$name" 18; then
    log "settings_presented $name attempt=cold"
  else
    log "WARN settings blank after cold poll, warm re-present: $name"
    xcrun simctl launch "$UDID" com.apple.Preferences >> "$ART/launch.log" 2>&1 || true
    sleep 3
    xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-pending-deeplink "$url" \
      || log "WARN pending-deeplink rewrite failed for $name"
    xcrun simctl launch "$UDID" "$APP_ID" >> "$ART/launch.log" 2>&1 \
      || log "WARN warm relaunch failed for $name"
    sleep 4
    if settings_poll "$name" 18; then
      log "settings_presented $name attempt=warm-retry"
    else
      log "cell_unverified form=$FORM item=$name reason=settings-content-not-presented-after-cold+warm-poll"
    fi
  fi
  sleep 3  # settle cloud/async content after first presentation
  shot "$name"
}
settings_items() {
  reset_sim_defs
  for slug in home city general location privacy whats-new upcoming ranking flow notice trains contact team about appearance language siri speedometer briefing fare-tip card-face map-download station-archive traffic-function ai construction reserved last-train-alert sdk-list data-sources copyright agreement; do
    cell "settings-$slug"
    if [ "$slug" = home ]; then
      settings_cell "settings-$FORM-home" "subwaymotion://tab?index=4"
    else
      settings_cell "settings-$FORM-$slug" "subwaymotion://settings?page=$slug"
    fi
  done
  reset_sim_defs
}
run_form() { # run_form <name> <orient> <angle-cmd> <target-pt>
  FORM="$1"
  log "form=$1 orient=$2 angle=$3 target_pt=$4"
  hinge -d "$UDID" orient "$2" >> "$ART/hinge.log" 2>&1 && log "form_${1}_orient=ok" || log "WARN form $1 orient failed"
  run_to 90 "hinge $3" hinge -d "$UDID" $3 >> "$ART/hinge.log" 2>&1 && log "form_${1}_angle=ok" || log "WARN form $1 angle failed"
  sleep 4
  log "form_${1}_posture=$(hinge -d "$UDID" posture --json 2>>"$ART/hinge.log" || echo unread)"
  reset_sim_defs
  xcrun simctl terminate "$UDID" "$APP_ID" 2>/dev/null || true
  xcrun simctl launch "$UDID" "$APP_ID" >> "$ART/launch.log" 2>&1 || log "WARN form $1 relaunch failed"
  sleep 9
  shot "core-$1-home-verify"
  OD=$(gate_dims "$ART/core-$1-home-verify-outer.png"); ID=$(gate_dims "$ART/core-$1-home-verify-inner.png")
  log "form_${1}_verify_outer_dims=$OD inner_dims=$ID"
  # iter16: verify active-screen pixels match the form; mismatch =
  # posture did not switch, mark form unverified and skip its cells.
  case "$1" in
    folded-portrait)       EXP="1398 2034"; GOT="$OD" ;;
    folded-left-landscape) EXP="2034 1398"; GOT="$OD" ;;
    full-landscape|half-landscape) EXP="2853 2007"; GOT="$ID" ;;
    full-portrait|half-portrait)   EXP="2007 2853"; GOT="$ID" ;;
    *) EXP=""; GOT="" ;;
  esac
  GOT=$(echo "$GOT" | sed 's/ *$//')
  if [ "$GOT" != "$EXP" ]; then
    log "form_${1}_unverified=home-verify dims got [$GOT] want [$EXP]; skipping cells"
    log "form_${1}_done=unverified"
    return 0
  fi
  log "form_${1}_verify=ok dims=$GOT"
  settings_items
  log "form_${1}_done=1"
}
# Folded forms: orient names as-is (gate-verified).
run_form folded-portrait portrait close "466x678"
run_form folded-left-landscape landscape-left close "678x466"
# Inner forms: orient SWAPPED (gate evidence).
run_form full-landscape portrait open "951x669"
run_form full-portrait landscape-left open "669x951"
run_form half-landscape portrait half "951x669"
run_form half-portrait landscape-left half "669x951"
log "half_landscape_split=unverified (gate batch: no split picture; column not faked)"
log "settings_batch_done=1"
ls -la "$ART"; cat "$SUMMARY"; log "RESULT settings-batch done home_after_sec=${HOME_AT:-unknown}"; exit 0

deeplink() { # deeplink <name> <url> <wait-sec>
  # iPad-verified: simctl openurl raises system "Open in 轻地铁?"
  # dialog (ruined run5 shots). Use app's metro-pending-deeplink
  # stash (consumed on didBecomeActive) + relaunch instead.
  log "deeplink $1 $2 (pending-deeplink+relaunch, no openurl dialog)"
  xcrun simctl terminate "$UDID" "$APP_ID" 2>/dev/null || true
  xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-pending-deeplink "$2" \
    || log "WARN pending-deeplink write failed for $1"
  xcrun simctl launch "$UDID" "$APP_ID" >> "$ART/launch.log" 2>&1 \
    || log "WARN relaunch failed for $1"
  sleep "${3:-10}"
  shot "$1"
}
urlenc() { python3 -c "import sys,urllib.parse;print(urllib.parse.quote(sys.argv[1]))" "$1"; }
orient() { # orient portrait|landscape[-left|-right] : hinge orient is
  # the Device Hub event; rotate only takes left|right and
  # `hinge orientation` only READS. devicectl takes a positional
  # portrait|landscapeLeft|landscapeRight and is a no-op on Duo.
  local h="$1" d="$1"
  case "$1" in
    landscape) h="landscape-left"; d="landscapeLeft" ;;
    landscape-left) d="landscapeLeft" ;;
    landscape-right) d="landscapeRight" ;;
  esac
  log "orient_try=$h"
  hinge -d "$UDID" orient "$h" >> "$ART/hinge.log" 2>&1 && log "orient_hinge=ok" || log "WARN orient_hinge failed $h"
  run_to 30 "devicectl orient" xcrun devicectl device orientation set --device "$UDID" "$d" >> "$ART/hinge.log" 2>&1 && log "orient_devicectl=ok" || true
  sleep 5
}
dims() { sips -g pixelWidth -g pixelHeight "$1" 2>/dev/null | awk '/pixel/{printf "%s ", $2}'; }

echo "== Live Activity / Dynamic Island (must-deliver, user 2026-12-17) =="
# Plan 西直门->国贸 again and give the app time to start the trip /
# Live Activity, then background it (launch Settings) so any island /
# sidebar / lock-screen presentation is visible on the outer display.
xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-sim-autostart-trip -bool YES || true
deeplink island-route "subwaymotion://route?from=$(urlenc 西直门)&to=$(urlenc 国贸)" 18
shot island-route-foreground
log "trip_started=$(xcrun simctl spawn "$UDID" defaults read "$APP_ID" metro-sim-trip-started 2>/dev/null || echo unread)"
log "la_last_result=$(xcrun simctl spawn "$UDID" defaults read "$APP_ID" laLastResult 2>/dev/null || echo unread)"
xcrun simctl launch "$UDID" com.apple.Preferences >> "$ART/launch.log" 2>&1 || true
sleep 8; shot island-backgrounded
# Top-region crop of the outer shot for the island close-up.
if [ -f "$ART/island-backgrounded-outer.png" ]; then
  sips -c 460 1398 --cropOffset 0 0 "$ART/island-backgrounded-outer.png" \
    --out "$ART/island-top-outer.png" >/dev/null 2>&1 \
    && log "shot island-top-outer ok (top 460px crop)" \
    || log "WARN island top crop failed"
fi
xcrun simctl launch "$UDID" "$APP_ID" >> "$ART/launch.log" 2>&1 || true
sleep 6; shot island-back-to-app

if past_deadline; then log "WARN past 55min deadline; skipping shortcuts+posture sets"; ls -la "$ART"; cat "$SUMMARY"; log "RESULT done (deadline-skip) home_after_sec=${HOME_AT:-unknown}"; exit 0; fi
echo "== Shortcuts / App Intent: ask first train (user 2026-12-17) =="
# Real Siri AI voice cannot run in Simulator (needs physical Apple
# Intelligence device, iOS 27.3); verify intent registration and try
# invoking via Shortcuts app / deep link, screenshot whatever shows.
log "siri_ai_voice=not_available_in_simulator (physical device only)"
xcrun simctl spawn "$UDID" defaults read "$APP_ID" AppleLanguages >> "$SUMMARY" 2>&1 || true
deeplink shortcut-first-train "subwaymotion://first-train?station=$(urlenc 西直门)" 10
xcrun simctl launch "$UDID" com.apple.shortcuts >> "$ART/launch.log" 2>&1 \
  && log "shortcuts_app_launched=ok" || log "WARN shortcuts app launch failed"
sleep 10; shot shortcuts-app
xcrun simctl launch "$UDID" "$APP_ID" >> "$ART/launch.log" 2>&1 || true
sleep 6; shot shortcut-back-to-app

echo "== Posture sets: folded + unfolded, route/island/pages (user 2026-12-17) =="
# Folded (closed) set first, then unfolded via hinge; every shot is
# outer+inner. If hinge is unavailable the folded set still ships and
# the gap is logged, never faked.
command -v hinge >/dev/null 2>&1 || run_to 240 "brew install hinge" brew install artemnovichkov/tap/hinge > "$ART/hinge-install.log" 2>&1 || log "WARN hinge install failed/timeout"
xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-sim-autostart-trip -bool YES || true
deeplink folded-station-detail "subwaymotion://first-train?station=$(urlenc 西直门)" 10
deeplink folded-route "subwaymotion://route?from=$(urlenc 西直门)&to=$(urlenc 国贸)" 18
log "folded_trip_started=$(xcrun simctl spawn "$UDID" defaults read "$APP_ID" metro-sim-trip-started 2>/dev/null || echo unread) la=$(xcrun simctl spawn "$UDID" defaults read "$APP_ID" laLastResult 2>/dev/null || echo unread)"
xcrun simctl launch "$UDID" com.apple.Preferences >> "$ART/launch.log" 2>&1 || true
sleep 8; shot folded-island-backgrounded
if [ -f "$ART/folded-island-backgrounded-outer.png" ]; then
  sips -c 460 1398 --cropOffset 0 0 "$ART/folded-island-backgrounded-outer.png" \
    --out "$ART/folded-island-top-outer.png" >/dev/null 2>&1 || true
fi
xcrun simctl launch "$UDID" "$APP_ID" >> "$ART/launch.log" 2>&1 || true
sleep 6
echo "== City picker folded (user 2026-12-17) =="
xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-sim-autostart-trip -bool NO || true
xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-sim-city-picker -bool YES || true
xcrun simctl spawn "$UDID" defaults delete "$APP_ID" metro-pending-deeplink 2>/dev/null || true
xcrun simctl terminate "$UDID" "$APP_ID" 2>/dev/null || true
xcrun simctl launch "$UDID" "$APP_ID" >> "$ART/launch.log" 2>&1 || log "WARN city-picker relaunch failed"
sleep 10; shot folded-city-picker
xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-sim-city-picker -bool NO || true
echo "== Map / line-map folded (iter12) =="
xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-sim-real-map -bool NO || true
xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-map-geo -bool NO || true
deeplink folded-line-map "subwaymotion://line-map" 12
xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-map-geo -bool YES || true
xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-sim-real-map -bool YES || true
deeplink folded-real-map "subwaymotion://line-map" 14
xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-sim-real-map -bool NO || true
xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-map-geo -bool NO || true
echo "== Portrait folded set (user 2026-12-17) =="
orient portrait
xcrun simctl launch "$UDID" "$APP_ID" >> "$ART/launch.log" 2>&1 || true
sleep 6; shot portrait-folded-home
log "portrait_folded_outer_dims=$(dims "$ART/portrait-folded-home-outer.png") inner_dims=$(dims "$ART/portrait-folded-home-inner.png")"
xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-sim-autostart-trip -bool YES || true
deeplink portrait-folded-station-detail "subwaymotion://first-train?station=$(urlenc 西直门)" 10
deeplink portrait-folded-route "subwaymotion://route?from=$(urlenc 西直门)&to=$(urlenc 国贸)" 18
log "portrait_folded_trip_started=$(xcrun simctl spawn "$UDID" defaults read "$APP_ID" metro-sim-trip-started 2>/dev/null || echo unread) la=$(xcrun simctl spawn "$UDID" defaults read "$APP_ID" laLastResult 2>/dev/null || echo unread)"
xcrun simctl launch "$UDID" com.apple.Preferences >> "$ART/launch.log" 2>&1 || true
sleep 8; shot portrait-folded-island-backgrounded
sips -c 460 1398 --cropOffset 0 0 "$ART/portrait-folded-island-backgrounded-outer.png" --out "$ART/portrait-folded-island-top-outer.png" >/dev/null 2>&1 || true
xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-sim-autostart-trip -bool NO || true
xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-sim-city-picker -bool YES || true
xcrun simctl spawn "$UDID" defaults delete "$APP_ID" metro-pending-deeplink 2>/dev/null || true
xcrun simctl terminate "$UDID" "$APP_ID" 2>/dev/null || true
xcrun simctl launch "$UDID" "$APP_ID" >> "$ART/launch.log" 2>&1 || true
sleep 10; shot portrait-folded-city-picker
xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-sim-city-picker -bool NO || true
orient landscape
if command -v hinge >/dev/null 2>&1 && run_to 60 "hinge open" hinge -d "$UDID" open >> "$ART/hinge.log" 2>&1; then
  sleep 6; shot unfolded-home
  xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-sim-autostart-trip -bool YES || true
  deeplink unfolded-route "subwaymotion://route?from=$(urlenc 西直门)&to=$(urlenc 国贸)" 18
  log "unfolded_trip_started=$(xcrun simctl spawn "$UDID" defaults read "$APP_ID" metro-sim-trip-started 2>/dev/null || echo unread) la=$(xcrun simctl spawn "$UDID" defaults read "$APP_ID" laLastResult 2>/dev/null || echo unread)"
  deeplink unfolded-station-detail "subwaymotion://first-train?station=$(urlenc 西直门)" 8
  xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-sim-autostart-trip -bool NO || true
  xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-sim-city-picker -bool YES || true
xcrun simctl spawn "$UDID" defaults delete "$APP_ID" metro-pending-deeplink 2>/dev/null || true
  xcrun simctl terminate "$UDID" "$APP_ID" 2>/dev/null || true
  xcrun simctl launch "$UDID" "$APP_ID" >> "$ART/launch.log" 2>&1 || log "WARN unfolded city-picker relaunch failed"
  sleep 10; shot unfolded-city-picker
  xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-sim-city-picker -bool NO || true
  echo "== Map / line-map unfolded (iter12) =="
  xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-sim-real-map -bool NO || true
  xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-map-geo -bool NO || true
  deeplink unfolded-line-map "subwaymotion://line-map" 12
  xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-map-geo -bool YES || true
  xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-sim-real-map -bool YES || true
  deeplink unfolded-real-map "subwaymotion://line-map" 14
  xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-sim-real-map -bool NO || true
  xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-map-geo -bool NO || true
  xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-sim-autostart-trip -bool YES || true
  deeplink unfolded-trip-again "subwaymotion://route?from=$(urlenc 西直门)&to=$(urlenc 国贸)" 18
  xcrun simctl launch "$UDID" com.apple.Preferences >> "$ART/launch.log" 2>&1 || true
  sleep 8; shot unfolded-island-backgrounded
  if [ -f "$ART/unfolded-island-backgrounded-outer.png" ]; then
    sips -c 460 1398 --cropOffset 0 0 "$ART/unfolded-island-backgrounded-outer.png" \
      --out "$ART/unfolded-island-top-outer.png" >/dev/null 2>&1 || true
  fi
  echo "== Portrait unfolded set (user 2026-12-17) =="
  orient portrait
  xcrun simctl launch "$UDID" "$APP_ID" >> "$ART/launch.log" 2>&1 || true
  sleep 6; shot portrait-unfolded-home
  log "portrait_unfolded_outer_dims=$(dims "$ART/portrait-unfolded-home-outer.png") inner_dims=$(dims "$ART/portrait-unfolded-home-inner.png") (inner portrait iff height>width)"
  xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-sim-autostart-trip -bool YES || true
  deeplink portrait-unfolded-station-detail "subwaymotion://first-train?station=$(urlenc 西直门)" 10
deeplink portrait-unfolded-route "subwaymotion://route?from=$(urlenc 西直门)&to=$(urlenc 国贸)" 18
  log "portrait_unfolded_trip_started=$(xcrun simctl spawn "$UDID" defaults read "$APP_ID" metro-sim-trip-started 2>/dev/null || echo unread) la=$(xcrun simctl spawn "$UDID" defaults read "$APP_ID" laLastResult 2>/dev/null || echo unread)"
  xcrun simctl launch "$UDID" com.apple.Preferences >> "$ART/launch.log" 2>&1 || true
  sleep 8; shot portrait-unfolded-island-backgrounded
  sips -c 460 1398 --cropOffset 0 0 "$ART/portrait-unfolded-island-backgrounded-outer.png" --out "$ART/portrait-unfolded-island-top-outer.png" >/dev/null 2>&1 || true
  xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-sim-autostart-trip -bool NO || true
  xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-sim-city-picker -bool YES || true
xcrun simctl spawn "$UDID" defaults delete "$APP_ID" metro-pending-deeplink 2>/dev/null || true
  xcrun simctl terminate "$UDID" "$APP_ID" 2>/dev/null || true
  xcrun simctl launch "$UDID" "$APP_ID" >> "$ART/launch.log" 2>&1 || true
  sleep 10; shot portrait-unfolded-city-picker
  xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-sim-city-picker -bool NO || true
  orient landscape
  run_to 60 "hinge close" hinge -d "$UDID" close >> "$ART/hinge.log" 2>&1 || log "WARN hinge close after unfolded set failed"
  sleep 6; shot folded-again-home
else
  log "WARN hinge unavailable/open failed: unfolded set missing (see hinge.log)"
fi

xcrun simctl spawn "$UDID" launchctl list 2>/dev/null | grep -i -E "subway|SubwayLite" >> "$SUMMARY" \
  || log "WARN app process not found at end (crash?)"
ls -la "$ART"
cat "$SUMMARY"
log "RESULT done home_after_sec=${HOME_AT:-unknown}"

# rerun 2026-12-17 07:19 CST: previous Codemagic Duo build #3 (2c5f9f5) was canceled mid-step; user asked to run now.

# retrigger 2026-12-17 09:06 CST: c8b6fde webhook did not create a Codemagic build (checked 08:36-09:05).

# iter6 2026-12-17: pending-deeplink bypass + reportWhatsNew off (run5 dialog/welcome fix)

# iter7 2026-12-17: autostart-trip + city-picker sim defaults (island/city shots)
# iter8 2026-12-17: notif prompt suppressed + portrait folded/unfolded sets
# iter11 2026-12-17: 26B39 + city-picker delayed-open fix (init+4s, clear stale deeplink)

# iter12 2026-12-18: 26B91 overall test + folded/unfolded line-map & real-map shots
