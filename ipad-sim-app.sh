#!/bin/bash
# iPad Pro 13-inch (portrait + landscape) simulator screenshot test for Subway-Lite.
# Runs on CircleCI (macos xcode: 27.3.0), branch ipad-circle-c74 only.
# Pinned app source: native-26h 19e0eed5faca7e572d35a96cf0a01431f2aab3fb
# ("26C74 home card time height", 2026-12-25T00:34:30Z).
#
# Adapted from:
#  - ipad-sim-app.sh (branch ipad-sim-test @ 423fbcf): iPad Pro 13 device pick
#    (M5 first, M4 fallback), portrait 2064x2752, landscape via Info.plist
#    orientation lock + reinstall (raw framebuffer turns sideways; PNG rotated
#    back upright), zh-Hans, light, status bar 9:41, TZ Asia/Shanghai.
#  - duo-sim-app-c74.sh (branch duo-circle-c74 @ 361d14c, CircleCI job #257):
#    PIN_SHA fetch into build copy, simulator-only build.sh patches (App Intents
#    metadata, dSYM strip before zip, timetable gate), reportWhatsNew off,
#    pending-deeplink pages, sim clock pin (10:00), core page matrix.
#
# Simulator-only patches live in the build copy; native-26h / duo-circle-c74 /
# ipad-sim-test are never modified.
set -u
set -o pipefail
ROOT="$PWD"
ART="$ROOT/ipad-artifacts"
mkdir -p "$ART"
SUMMARY="$ART/summary.txt"
: > "$SUMMARY"
log() { echo "[ipad] $*"; echo "$*" >> "$SUMMARY"; }
APP_ID="com.SubwayLite.Au"
# Runner is UTC; Beijing metro is outside operating hours at some UTC times.
export TZ=Asia/Shanghai
export SIMCTL_CHILD_TZ=Asia/Shanghai

# --- anti-hang (copied from duo-sim-app-c74.sh) ---
SCRIPT_START=$(date +%s)
DEADLINE=$((SCRIPT_START + 3900))  # 65 min soft deadline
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

# ROTATE_SHOT: "0" = store PNG as captured (portrait), "270"/"90" = sips -r
# degrees (clockwise) applied after capture for the landscape set (the raw
# iPad framebuffer stays 2064x2752 with the UI lying on its side).
ROTATE_SHOT="0"
shot() { # shot <name>
  local name="$1" out="$ART/$1.png"
  xcrun simctl status_bar "$UDID" override \
    --time "9:41" --batteryState charged --batteryLevel 100 \
    --wifiBars 3 --cellularBars 4 >/dev/null 2>&1 || true
  if xcrun simctl io "$UDID" screenshot --mask=black "$out" 2>/dev/null; then
    # Self-heal: if the app was still on the blue launch poster, wait and re-shoot.
    local tries=0
    while is_splash_blue "$out" >/dev/null 2>&1 && [ "$tries" -lt 8 ]; do
      tries=$((tries+1)); log "WARN shot $name caught splash; retry $tries"
      sleep 3
      xcrun simctl io "$UDID" screenshot --mask=black "$out" 2>/dev/null || break
    done
    local w h
    w=$(sips -g pixelWidth  "$out" | awk '/pixelWidth/  {print $2}')
    h=$(sips -g pixelHeight "$out" | awk '/pixelHeight/ {print $2}')
    if [ "$ROTATE_SHOT" != "0" ] && [ -n "$w" ] && [ -n "$h" ] && [ "$h" -gt "$w" ]; then
      sips -r "$ROTATE_SHOT" "$out" >/dev/null 2>&1 \
        && log "shot $name rotated cw$ROTATE_SHOT" || log "WARN rotate $name failed"
      w=$(sips -g pixelWidth  "$out" | awk '/pixelWidth/  {print $2}')
      h=$(sips -g pixelHeight "$out" | awk '/pixelHeight/ {print $2}')
    fi
    log "shot $name ok ${w}x${h}"
  else
    log "WARN shot $name failed"
  fi
}

# is_boot_or_black <png> : exit 0 if near-black (boot logo / black screen).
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

# is_splash_blue <png> : exit 0 if the blue launch poster fills the screen
# (calibrated on ipad-sim-test shots: splash bluefrac ~0.92, pages <0.1).
is_splash_blue() {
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
blue = total = 0
for y in range(0, h, 8):
    base = off + y * row
    for x in range(0, w, 8):
        p = base + x * bpp
        if p + 2 >= len(d):
            continue
        b, g, r = d[p], d[p+1], d[p+2]
        total += 1
        if (b - r) > 50 and b > 120:
            blue += 1
if total == 0:
    sys.exit(1)
frac = blue / total
print("bluefrac=%.3f" % frac)
sys.exit(0 if frac > 0.55 else 1)
PY
}

# is_mostly_white <png> : exit 0 if near-white frac > 0.92 (blank page).
is_mostly_white() {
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

# status_metrics <png> : prints TL / RE / BR dark-pixel fractions used to tell
# whether an iPad screenshot is a sideways landscape frame (status bar text
# along the right edge, RE high) or an upright frame (status bar text at the
# top-left, TL high). Calibrated on ipad-sim-test shots: sideways raw
# RE=0.084 TL=0.031; upright rotated TL=0.084 RE=0.000.
status_metrics() {
  local bmp="$ART/.probe.bmp"
  sips -s format bmp "$1" --out "$bmp" >/dev/null 2>&1 || { echo "ERR"; return 1; }
  python3 - "$bmp" <<'PY'
import struct, sys
d = open(sys.argv[1], 'rb').read()
off = struct.unpack_from('<I', d, 10)[0]
w, h = struct.unpack_from('<ii', d, 18)
bpp = struct.unpack_from('<H', d, 28)[0] // 8
if bpp < 3 or w == 0 or h == 0:
    print("ERR"); sys.exit(1)
h = abs(h)
row = ((w * bpp + 3) // 4) * 4
def df(x0, x1, y0, y1):
    dark = total = 0
    for y in range(int(y0 * h), int(y1 * h), 4):
        base = off + y * row
        for x in range(int(x0 * w), int(x1 * w), 4):
            p = base + x * bpp
            if p + 2 >= len(d):
                continue
            b, g, r = d[p], d[p+1], d[p+2]
            total += 1
            if r + g + b < 300:
                dark += 1
    return dark / total if total else 0.0
tl = df(0.004, 0.14, 0.010, 0.045)
re = df(0.960, 0.997, 0.012, 0.14)
br = df(0.86, 0.996, 0.955, 0.995)
print("TL=%.4f RE=%.4f BR=%.4f" % (tl, re, br))
sys.exit(0 if (tl > 0.008 and tl > br * 1.2) else 1)
PY
}
is_upright() { status_metrics "$1" >/dev/null 2>&1; }
is_sideways() { # exit 0 if sideways landscape frame
  local m tl re
  m=$(status_metrics "$1" 2>/dev/null) || true
  tl=$(echo "$m" | sed -n 's/.*TL=\([0-9.]*\).*/\1/p')
  re=$(echo "$m" | sed -n 's/.*RE=\([0-9.]*\).*/\1/p')
  [ -n "$tl" ] && [ -n "$re" ] && python3 -c "import sys; sys.exit(0 if float('$re')>0.02 and float('$re')>float('$tl')*1.3 else 1)"
}

echo "== Xcode =="
ls -d /Applications/Xcode*.app 2>/dev/null
for CAND in /Applications/Xcode_27.3.app /Applications/Xcode-27.3.app \
            /Applications/Xcode_27.2.app /Applications/Xcode-27.2.app; do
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
  xcrun simctl list devicetypes | grep -i ipad >> "$SUMMARY" 2>&1 || true
  exit 2
fi
log "device_type=$DEVICE_TYPE"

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
        ver = r.get("version", "0")
        try:
            key = tuple(int(x) for x in ver.split("."))
        except Exception:
            key = (0,)
        cands.append((key, r["identifier"]))
cands.sort()
print(cands[-1][1] if cands else "")
PY
)
if [ -z "$RUNTIME" ]; then
  log "FAIL no iOS runtime supports $DEVICE_TYPE"
  xcrun simctl list runtimes >> "$SUMMARY" 2>&1 || true
  exit 3
fi
log "runtime=$RUNTIME"

echo "== Build simulator app (patched copy inside clone, branch build.sh untouched) =="
BUILD_DIR="$ROOT/ipad-sim-build-copy"
rm -rf "$BUILD_DIR"; mkdir -p "$BUILD_DIR"
PIN_SHA=19e0eed5faca7e572d35a96cf0a01431f2aab3fb
if git fetch --depth 1 origin "$PIN_SHA" >> "$ART/fetch-native.log" 2>&1 \
   && git archive FETCH_HEAD | tar -x -C "$BUILD_DIR"; then
  log "code_source=native-26h $(git rev-parse --short FETCH_HEAD) pinned=26C74"
  grep -A1 MetroTrainBuild "$BUILD_DIR/app/Info.plist" | tail -1 >> "$SUMMARY" || true
  if ! grep -q "26C74" "$BUILD_DIR/app/Info.plist"; then
    log "FAIL pinned code is not 26C74; stopping, not testing another build"
    exit 10
  fi
  log "version_pinned=26C74 verified in Info.plist pin_sha=$PIN_SHA"
else
  log "FAIL fetch pinned commit failed; stopping (no fallback build)"
  tail -n 20 "$ART/fetch-native.log" || true
  exit 10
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
# non-fatal warnings; dSYM strip before zip; timetable/ dir-entry gate.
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
src = "\n".join(lines)
# Defensive (26C74): dSYMs must never enter the IPA; strip from Payload first.
a = 'echo "== 4. package IPA =="\ncd build'
b = 'echo "== 4. package IPA =="\nfind build/Payload -name "*.dSYM" -type d -prune -exec rm -rf {} + || true\ncd build'
print("sim patch strip-dsym-from-payload x%d" % src.count(a))
src = src.replace(a, b, 1)
# Defensive (26C74): the widget appex timetable gate must ignore the zip
# directory entry `timetable/` (19e0eed5 already filters `not n.endswith("/")`;
# keep the workaround if an older/pinned build lacks it).
if 'appex_tt = sorted(n for n in names' in src and 'not n.endswith("/")' not in src:
    a2 = ('appex_tt = sorted(n for n in names\n'
          '                  if n.startswith(app + "PlugIns/LiveActivityWidget.appex/timetable/"))')
    b2 = a2 + '\nappex_tt = [n for n in appex_tt if not n.endswith("/")]'
    print("sim patch timetable-gate-dir x%d" % src.count(a2))
    src = src.replace(a2, b2, 1)
else:
    print("sim patch timetable-gate-dir: not needed (gate already filters dir entries or anchor moved)")
open('build.sh', 'w').write(src)
PY
# Simulator-only: skip What's New / welcome pages (iPad-verified; branch
# sources untouched). Only patch files that exist on the pinned tree.
for f in web/template.html web/offline/index.html; do
  if [ -f "$f" ]; then
    sed -i '' 's/reportWhatsNew() {/reportWhatsNew() { return; \/\/ simulator-screenshots/' "$f"
  fi
done
log "whatsnew_patched_lines=$(grep -c "simulator-screenshots" web/template.html 2>/dev/null || echo 0)"
# Simulator-only Swift patches (same verified body as duo run #257 on 26C74).
python3 - <<'PYEOF' >> "$SUMMARY" 2>&1
src = open('app/TransferView.swift').read()
# city picker: delayed open from init, clearing competing pages.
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
# real-map shot via line-map host without stepping geo mode aside
ad = open('app/AppDelegate.swift').read()
a3 = '''        case "line-map":'''
b3 = '''        case "line-map":
            if UserDefaults.standard.bool(forKey: "metro-sim-real-map") { setWebTab(index: 1); return }'''
print("sim patch real-map x%d" % ad.count(a3)); ad = ad.replace(a3, b3, 1)
open('app/AppDelegate.swift', 'w').write(ad)
# suppress notification-authorization prompts (simctl has no notifications service)
import glob
for fn in glob.glob('app/*.swift'):
    t = open(fn).read(); o = t
    t = t.replace('center.requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }',
                  '/* simulator: notif prompt suppressed */')
    t = t.replace('center.requestAuthorization(options: [.alert, .sound, .badge]) { [weak self] granted, _ in',
                  'DispatchQueue.main.async { [weak self] in let granted = true; _ = granted;')
    if t != o: print('sim patch notif-prompt', fn); open(fn, 'w').write(t)
# tab/time deep-link hosts
ad = open('app/AppDelegate.swift').read()
a4 = '''        default:
            break
        }
    }

    override func observeValue'''
b4 = '''        case "tab":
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
print("sim patch tab/time hosts x%d" % ad.count(a4)); ad = ad.replace(a4, b4, 1)
open('app/AppDelegate.swift', 'w').write(ad)
tv = open('app/TransferView.swift').read()
a5 = '''                UserDefaults.standard.set(true, forKey: "metro-sim-city-opened")
            }
        }'''
b5 = a5 + '''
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
print("sim patch station-picker x%d" % tv.count(a5)); tv = tv.replace(a5, b5, 1)
# pin operating-hours clock (metro-sim-clock, e.g. 10:00)
a7 = """        if let p = UserDefaults.standard.string(forKey: "metro-payment"),"""
b7 = """        if let simClock = UserDefaults.standard.string(forKey: "metro-sim-clock"), !simClock.isEmpty {
            departTime = simClock
        }
""" + a7
print("sim patch sim-clock x%d" % tv.count(a7)); tv = tv.replace(a7, b7, 1)
# cityDidChange resets departTime = nil after init; re-apply the pinned clock.
a8 = '        departTime = nil; searchDate = nil; arriveTarget = nil; pendingCond = nil; routeTab = "rec"'
b8 = a8 + '''
        if let simClock = UserDefaults.standard.string(forKey: "metro-sim-clock"), !simClock.isEmpty {
            departTime = simClock
        }'''
print("sim patch sim-clock-after-city x%d" % tv.count(a8)); tv = tv.replace(a8, b8, 1)
a6 = '''        if UserDefaults.standard.bool(forKey: "metro-sim-autostart-trip") {'''
b6 = '''        if UserDefaults.standard.bool(forKey: "metro-sim-route-detail") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { [weak self] in
                guard let self = self else { return }
                if let first = self.sortedRoutes.first { self.pickSortedRoute(first) }
                UserDefaults.standard.set(true, forKey: "metro-sim-route-detail-opened"); UserDefaults.standard.synchronize()
            }
        }
''' + a6
print("sim patch route-detail x%d" % tv.count(a6)); tv = tv.replace(a6, b6, 1)
open('app/TransferView.swift', 'w').write(tv)
ss = open('app/StationsSearchView.swift').read()
subs = [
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
 ("""                    if let name = store.station {
                        StationsStationDetailView(engine: e, station: name)""",
  """                    if let name = store.station {
                        if UserDefaults.standard.bool(forKey: "metro-sim-timetable") {
                            StationsFullDayTimetableView(translate: { store.t($0, $1) }, engine: e, station: "西直门", lineKey: "2", dirName: e.dirsFor(station: "西直门", line: "2").first?.dir ?? "", now: Date())
                        } else {
                            StationsStationDetailView(engine: e, station: name)
                        }"""),
]
for a, b in subs:
    print("sim patch timetable x%d: %s" % (ss.count(a), a[:40])); ss = ss.replace(a, b, 1)
open('app/StationsSearchView.swift', 'w').write(ss)
PYEOF
echo "-- remaining iphoneos refs (comments ok) --"
grep -n "iphoneos" build.sh | head -n 20 || true
if run_to 2700 "build.sh" bash build.sh > "$ART/build.log" 2>&1; then
  log "simulator_build=ok"
else
  log "FAIL simulator_build (see build.log tail)"
  tail -n 80 "$ART/build.log"
  exit 5
fi
tail -n 20 "$ART/build.log"
cd "$ROOT"

echo "== Boot iPad Pro 13 simulator (after build; M5/M4 device) =="
UDID=$(xcrun simctl create "iPad-Pro-13-QA" "$DEVICE_TYPE" "$RUNTIME") || {
  log "FAIL simctl create"; exit 6; }
log "udid=$UDID"
xcrun simctl boot "$UDID" 2>&1 | tee "$ART/boot.log" || true
BOOT_START=$(date +%s)
HOME_AT=""
REBOOTED=""
while :; do
  ELAPSED=$(( $(date +%s) - BOOT_START ))
  if [ "$ELAPSED" -lt 30 ]; then sleep 10; continue; fi
  xcrun simctl io "$UDID" screenshot --mask=black "$ART/boot-poll.png" 2>/dev/null || true
  STATS=$(is_boot_or_black "$ART/boot-poll.png" 2>/dev/null); IS_BOOT=$?
  SB_PID=$(xcrun simctl spawn "$UDID" launchctl list 2>/dev/null | grep -i springboard | awk '{print $1}' | head -1)
  log "boot_poll elapsed=${ELAPSED}s $STATS springboard_pid=${SB_PID:-none}"
  if [ "$IS_BOOT" -ne 0 ] && [ -n "$SB_PID" ]; then
    HOME_AT=$ELAPSED
    log "home_screen_confirmed_after_sec=$ELAPSED"
    break
  fi
  if [ "$ELAPSED" -ge 600 ] && [ -z "$SB_PID" ] && [ -z "$REBOOTED" ]; then
    REBOOTED=1; log "re-issuing simctl boot at ${ELAPSED}s (SpringBoard still none)"
    xcrun simctl boot "$UDID" >> "$ART/boot.log" 2>&1 || true
  fi
  if [ "$ELAPSED" -ge 1200 ]; then
    log "FAIL home screen not reached after 1200s"
    shot boot-timeout
    xcrun simctl list devices booted >> "$SUMMARY" 2>&1 || true
    exit 7
  fi
  sleep 20
done
shot ipad-boot-home

echo "== Simplified Chinese + light appearance + status bar =="
xcrun simctl spawn "$UDID" defaults write NSGlobalDomain AppleLanguages -array "zh-Hans" || true
xcrun simctl spawn "$UDID" defaults write NSGlobalDomain AppleLocale -string "zh_CN" || true
xcrun simctl spawn "$UDID" defaults write "$APP_ID" AppleLanguages -array "zh-Hans" || true
xcrun simctl spawn "$UDID" launchctl kickstart -k system/com.apple.SpringBoard 2>/dev/null || true
sleep 12
xcrun simctl ui "$UDID" appearance light || true
shot ipad-sim-home

APP="$BUILD_DIR/build/Payload/Subway Tools.app"
if [ ! -d "$APP" ]; then log "FAIL app bundle missing: $APP"; exit 8; fi
# Keep all extensions like the Duo run (PlugIns + Watch); inventory them.
find "$APP/PlugIns" "$APP/Watch" -maxdepth 2 \( -name "*.appex" -o -name "*.app" \) \
  -print >> "$SUMMARY" 2>/dev/null || true
log "extensions=all kept (PlugIns + Watch; install falls back without Watch only if installd rejects it)"
# Force simulator platform keys on every bundle (main, appexes, Watch) with
# python plistlib (plutil -json truncated the plist in an earlier run).
python3 - "$APP" <<'PYEOF'
import glob, os, plistlib, sys
app = sys.argv[1]
def patch(path, platforms, dtname, fallback_id):
    d = plistlib.load(open(path, 'rb'))
    if not d.get('CFBundleIdentifier'):
        d['CFBundleIdentifier'] = fallback_id
        print('WARN filled missing CFBundleIdentifier:', path, fallback_id)
    d['CFBundleSupportedPlatforms'] = platforms
    d['DTPlatformName'] = dtname
    plistlib.dump(d, open(path, 'wb'))
    d2 = plistlib.load(open(path, 'rb'))
    print('bundle:', path, '| id=', d2.get('CFBundleIdentifier'),
          '| platforms=', d2.get('CFBundleSupportedPlatforms'))
patch(os.path.join(app, 'Info.plist'), ['iPhoneSimulator'], 'iphonesimulator', 'com.SubwayLite.Au')
for path in sorted(glob.glob(os.path.join(app, "PlugIns", "*.appex", "Info.plist"))):
    name = os.path.basename(os.path.dirname(path)).replace('.appex', '')
    patch(path, ['iPhoneSimulator'], 'iphonesimulator', 'com.SubwayLite.Au.' + name)
for path in sorted(glob.glob(os.path.join(app, "Watch", "*.app", "Info.plist"))):
    patch(path, ['WatchSimulator'], 'watchsimulator', 'com.SubwayLite.Au.watchkitapp')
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
codesign -f -s - --entitlements "$ENT" "$APP" || { log "FAIL codesign app bundle"; exit 8; }
codesign --verify --deep "$APP" >> "$SUMMARY" 2>&1 \
  && log "codesign_verify_deep=ok" || log "WARN codesign verify --deep failed (see summary)"

echo "== Install =="
xcrun simctl privacy "$UDID" grant all "$APP_ID" 2>/dev/null || true
if SIMCTL_TO=300 xcrun simctl install "$UDID" "$APP" >> "$ART/install.log" 2>&1; then
  log "install=ok"
else
  log "WARN install with Watch failed (see install.log); retrying without Watch, PlugIns kept"
  rm -rf "$APP/Watch"
  codesign -f -s - --entitlements "$ENT" "$APP" || true
  if SIMCTL_TO=300 xcrun simctl install "$UDID" "$APP" >> "$ART/install.log" 2>&1; then
    log "install=ok_without_watch"
  else
    log "FAIL install"; tail -n 20 "$ART/install.log"; exit 9
  fi
fi
xcrun simctl privacy "$UDID" grant all "$APP_ID" 2>/dev/null || true
# Beijing location so nearby-station UI has real data.
xcrun simctl location "$UDID" set 39.9401,116.3556 2>/dev/null || log "WARN simctl location set failed"
# Pre-seed privacy consent + pinned daytime clock (test setup only).
xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-privacyPolicyVersion "2026-12-08" \
  && log "seeded_privacy_consent=2026-12-08" || log "WARN seeding consent failed"
setdef() { local k="$1"; shift; xcrun simctl spawn "$UDID" defaults write "$APP_ID" "$k" "$@" 2>/dev/null || log "WARN setdef $k failed"; }
deldef() { xcrun simctl spawn "$UDID" defaults delete "$APP_ID" "$1" 2>/dev/null || true; }
setdef metro-sim-clock -string "10:00"
log "sim_clock=10:00 (departTime pinned in sim copy; TZ=Asia/Shanghai)"

wait_app() { # wait_app <label> [max-sec]: wait until the blue splash poster is gone
  local label="$1" max="${2:-50}"
  local start; start=$(date +%s); local streak=0
  sleep 3
  while :; do
    xcrun simctl io "$UDID" screenshot --mask=black "$ART/.wait.png" 2>/dev/null || true
    if [ -f "$ART/.wait.png" ] && ! is_splash_blue "$ART/.wait.png" >/dev/null 2>&1; then
      streak=$((streak+1))
      if [ "$streak" -ge 2 ]; then sleep 2; return 0; fi
    else
      streak=0
    fi
    if [ $(( $(date +%s) - start )) -ge "$max" ]; then
      log "WARN wait_app $label still splash after ${max}s"
      return 1
    fi
    sleep 3
  done
}

echo "== Launch + portrait home =="
if ! xcrun simctl launch "$UDID" "$APP_ID" 2>&1 | tee "$ART/launch.log"; then
  log "FAIL launch (see launch.log)"; shot launch-failed; exit 10
fi
wait_app "portrait-home" 60
xcrun simctl spawn "$UDID" launchctl list 2>/dev/null | grep -i -E "subway|SubwayLite" >> "$SUMMARY" \
  || log "WARN app process not found in launchctl list"
shot "ipad-portrait-home"

urlenc() { python3 -c "import sys,urllib.parse;print(urllib.parse.quote(sys.argv[1]))" "$1"; }
reset_sim_defs() {
  setdef metro-sim-autostart-trip -bool NO
  setdef metro-sim-route-detail -bool NO
  setdef metro-sim-city-picker -bool NO
  setdef metro-sim-real-map -bool NO
  setdef metro-sim-timetable -bool NO
  setdef metro-map-geo -bool NO
  deldef metro-sim-page
  deldef metro-pending-deeplink
}
deeplink() { # deeplink <name> <url> <extra-wait-sec>
  xcrun simctl terminate "$UDID" "$APP_ID" 2>/dev/null || true
  xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-pending-deeplink "$2" \
    || log "WARN pending-deeplink write failed for $1"
  xcrun simctl launch "$UDID" "$APP_ID" >> "$ART/launch.log" 2>&1 \
    || log "WARN relaunch failed for $1"
  wait_app "$1" 50
  sleep "${3:-3}"
  shot "$1"
}
# Route pages: warm the app first (engine ready), background it, then the
# pending deeplink is consumed on didBecomeActive (cold-launch race fix).
deeplink_warm() { # deeplink_warm <name> <url> <extra-wait-sec>
  deldef metro-pending-deeplink
  xcrun simctl terminate "$UDID" "$APP_ID" 2>/dev/null || true
  xcrun simctl launch "$UDID" "$APP_ID" >> "$ART/launch.log" 2>&1 \
    || log "WARN warm launch failed for $1"
  wait_app "warm-$1" 50
  xcrun simctl launch "$UDID" com.apple.Preferences >> "$ART/launch.log" 2>&1 || true
  sleep 3
  xcrun simctl spawn "$UDID" defaults write "$APP_ID" metro-pending-deeplink "$2" \
    || log "WARN pending-deeplink write failed for $1"
  xcrun simctl launch "$UDID" "$APP_ID" >> "$ART/launch.log" 2>&1 \
    || log "WARN warm relaunch failed for $1"
  sleep "${3:-5}"
  shot "$1"
}
FORM="portrait"
cell() { log "cell form=$FORM item=$1"; }
core_items() {
  reset_sim_defs
  cell tab-ride;        deeplink "ipad-$FORM-tab-ride" "subwaymotion://tab?index=0" 3
  cell tab-map;         deeplink "ipad-$FORM-tab-map" "subwaymotion://line-map" 4
  cell tab-stations;    deeplink "ipad-$FORM-tab-stations" "subwaymotion://tab?index=2" 3
  cell tab-notes;       deeplink "ipad-$FORM-tab-notes" "subwaymotion://tab?index=3" 3
  cell tab-settings;    deeplink "ipad-$FORM-tab-settings" "subwaymotion://tab?index=4" 3
  reset_sim_defs; setdef metro-sim-page -string from-picker
  cell from-picker;     deeplink "ipad-$FORM-from-picker" "subwaymotion://tab?index=0" 5
  reset_sim_defs; setdef metro-sim-page -string to-picker
  cell to-picker;       deeplink "ipad-$FORM-to-picker" "subwaymotion://tab?index=0" 5
  reset_sim_defs
  cell query-time;      deeplink "ipad-$FORM-query-time" "subwaymotion://sim-time" 4
  cell route-options;   deeplink_warm "ipad-$FORM-route-options" "subwaymotion://route?from=$(urlenc 西直门)&to=$(urlenc 国贸)" 5
  reset_sim_defs; setdef metro-sim-route-detail "-bool" "YES"
  cell route-detail;    deeplink_warm "ipad-$FORM-route-detail" "subwaymotion://route?from=$(urlenc 西直门)&to=$(urlenc 国贸)" 6
  reset_sim_defs; setdef metro-sim-city-picker -bool YES
  cell city-picker;     deeplink "ipad-$FORM-city-picker" "subwaymotion://tab?index=0" 6
  reset_sim_defs
  cell station-detail;  deeplink "ipad-$FORM-station-detail" "subwaymotion://first-train?station=$(urlenc 西直门)" 4
  reset_sim_defs; setdef metro-map-geo "-bool" "YES"; setdef metro-sim-real-map "-bool" "YES"
  cell real-map;        deeplink "ipad-$FORM-real-map" "subwaymotion://line-map" 6
  reset_sim_defs
  cell line-map;        deeplink "ipad-$FORM-line-map" "subwaymotion://line-map" 4
  setdef metro-line-view-mode -string diagram
  cell tongchang;       deeplink "ipad-$FORM-tongchang" "subwaymotion://timetable?line=$(urlenc 2号线)" 5
  setdef metro-line-view-mode -string list
  reset_sim_defs; setdef metro-sim-timetable "-bool" "YES"
  cell timetable;       deeplink "ipad-$FORM-timetable" "subwaymotion://first-train?station=$(urlenc 西直门)" 5
  reset_sim_defs; setdef metro-sim-autostart-trip "-bool" "YES"
  cell island;          deeplink_warm "ipad-$FORM-island-route" "subwaymotion://route?from=$(urlenc 西直门)&to=$(urlenc 国贸)" 8
  log "core_${FORM}_island_shot=1"
  xcrun simctl launch "$UDID" com.apple.Preferences >> "$ART/launch.log" 2>&1 || true
  sleep 6; shot "ipad-$FORM-island-backgrounded"
  xcrun simctl launch "$UDID" "$APP_ID" >> "$ART/launch.log" 2>&1 || true
  sleep 4; shot "ipad-$FORM-island-return"
  reset_sim_defs
}

echo "== Portrait core batch (2064x2752) =="
core_items
log "portrait_batch_done=1"

if past_deadline; then log "WARN past deadline before landscape; skipping landscape"; ls -la "$ART"; cat "$SUMMARY"; log "RESULT done (deadline-skip)"; exit 0; fi

echo "== Landscape set: lock orientations in plist, reinstall =="
FORM="landscape"
xcrun simctl terminate "$UDID" "$APP_ID" 2>/dev/null || true
python3 - "$APP/Info.plist" <<'PYEOF'
import plistlib, sys
path = sys.argv[1]
d = plistlib.load(open(path, 'rb'))
land = ['UIInterfaceOrientationLandscapeLeft']
d['UISupportedInterfaceOrientations'] = land
d['UISupportedInterfaceOrientations~ipad'] = land
d['UIRequiresFullScreen'] = True
plistlib.dump(d, open(path, 'wb'))
d2 = plistlib.load(open(path, 'rb'))
print('landscape plist ok', d2.get('UISupportedInterfaceOrientations~ipad'), 'fullscreen=', d2.get('UIRequiresFullScreen'))
PYEOF
codesign -f -s - --entitlements "$ENT" "$APP" || log "WARN landscape codesign failed"
if SIMCTL_TO=300 xcrun simctl install "$UDID" "$APP" >> "$ART/install.log" 2>&1; then
  log "landscape_install=ok"
else
  log "WARN landscape install failed"; tail -n 10 "$ART/install.log"
fi
xcrun simctl privacy "$UDID" grant all "$APP_ID" 2>/dev/null || true
xcrun simctl launch "$UDID" "$APP_ID" >> "$ART/launch.log" 2>&1 || log "WARN landscape launch failed"
wait_app "landscape-home" 60
# Probe the raw framebuffer. On iPad the framebuffer stays 2064x2752 even when
# the app is locked to landscape (UI lies on its side); is_upright() checks
# whether the status-bar text sits at the top-left (TL high, calibrated: upright
# portrait pages TL 0.038-0.52, upright rotated landscape TL 0.077, sideways raw
# TL 0.001). If the probe is not upright, try cw90 / cw270 / 180 and keep the
# rotation that is upright for every later landscape shot.
xcrun simctl io "$UDID" screenshot --mask=black "$ART/.land-probe.png" >/dev/null 2>&1 || true
PROBE_M=$(status_metrics "$ART/.land-probe.png" 2>/dev/null || true); [ -n "$PROBE_M" ] && [ "${PROBE_M#TL=}" != "$PROBE_M" ] || PROBE_M="ERR $PROBE_M"
log "landscape_probe_raw=$PROBE_M"
ROTATE_SHOT="0"
if is_upright "$ART/.land-probe.png"; then
  log "landscape_rotation=none (probe already upright: app still in portrait, shots stay 2064x2752)"
else
  for deg in 90 270 180; do
    cp "$ART/.land-probe.png" "$ART/.rot-test.png"
    sips -r "$deg" "$ART/.rot-test.png" >/dev/null 2>&1 || true
    if is_upright "$ART/.rot-test.png"; then
      ROTATE_SHOT="$deg"; log "landscape_rotation=cw$deg landscape_rot_check=$(status_metrics "$ART/.rot-test.png" 2>/dev/null || true)"; break
    fi
  done
  if [ "$ROTATE_SHOT" = "0" ]; then
    ROTATE_SHOT="90"; log "WARN landscape_rotation heuristic unclear; defaulting cw90"
  fi
fi
rm -f "$ART/.rot-test.png" "$ART/.land-probe.png"
shot "ipad-landscape-home"
HOME_D=$(sips -g pixelWidth -g pixelHeight "$ART/ipad-landscape-home.png" 2>/dev/null | awk '/pixel/{printf "%s ", $2}')
log "landscape_home_dims=$HOME_D (want 2752 2064)"

echo "== Landscape core batch (2752x2064) =="
core_items
log "landscape_batch_done=1"

xcrun simctl spawn "$UDID" launchctl list 2>/dev/null | grep -i -E "subway|SubwayLite" >> "$SUMMARY" \
  || log "WARN app process not found at end (crash?)"
echo "== Screenshot sizes =="
for f in "$ART"/ipad-*.png; do
  [ -f "$f" ] || continue
  w=$(sips -g pixelWidth  "$f" | awk '/pixelWidth/  {print $2}')
  h=$(sips -g pixelHeight "$f" | awk '/pixelHeight/ {print $2}')
  log "size $(basename "$f") ${w}x${h}"
done
log "png_count=$(ls "$ART"/ipad-*.png 2>/dev/null | wc -l | tr -d ' ')"
ls -la "$ART"
cat "$SUMMARY"
log "RESULT done home_after_sec=${HOME_AT:-unknown}"
