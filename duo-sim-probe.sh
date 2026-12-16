#!/bin/bash
# Probe: can this cloud Mac create/boot an iPhone Duo simulator?
# Run on Codemagic mac_mini_m2 (Xcode 27.2) on a throwaway branch.
set -u
mkdir -p duo-artifacts
echo "== Xcode =="
ls -d /Applications/Xcode*.app 2>/dev/null
xcodebuild -version
echo "== Duo device type =="
xcrun simctl list devicetypes | grep -i duo || echo "NO DUO DEVICE TYPE"
echo "== Runtimes (identifier / build / supports Duo) =="
xcrun simctl list runtimes -j > duo-artifacts/runtimes.json
python3 - <<'PY'
import json
d = json.load(open("duo-artifacts/runtimes.json"))
for r in d.get("runtimes", []):
    types = [t.get("identifier", "") for t in r.get("supportedDeviceTypes", [])]
    duo = any("iPhone-Duo" in t for t in types)
    print(r.get("identifier"), r.get("buildversion"), "types=%d" % len(types), "Duo=%s" % duo)
PY
# Pick a Duo-capable runtime identifier, if any.
RUNTIME=$(python3 - <<'PY'
import json
d = json.load(open("duo-artifacts/runtimes.json"))
for r in d.get("runtimes", []):
    types = [t.get("identifier", "") for t in r.get("supportedDeviceTypes", [])]
    if any("iPhone-Duo" in t for t in types) and r.get("isAvailable", True):
        print(r["identifier"]); break
PY
)
if [ -z "$RUNTIME" ]; then
  echo "NO DUO-CAPABLE RUNTIME INSTALLED; downloading iOS platform (~8.3 GB)..."
  xcodebuild -downloadPlatform iOS || echo "downloadPlatform failed"
  xcrun simctl list runtimes -j > duo-artifacts/runtimes-after-download.json
  RUNTIME=$(python3 - <<'PY'
import json
d = json.load(open("duo-artifacts/runtimes-after-download.json"))
for r in d.get("runtimes", []):
    types = [t.get("identifier", "") for t in r.get("supportedDeviceTypes", [])]
    if any("iPhone-Duo" in t for t in types) and r.get("isAvailable", True):
        print(r["identifier"]); break
PY
)
fi
if [ -z "$RUNTIME" ]; then
  echo "RESULT: Duo simulator NOT available on this runner (no Duo runtime)"
  exit 2
fi
echo "Using runtime: $RUNTIME"
UDID=$(xcrun simctl create "Duo-QA" com.apple.CoreSimulator.SimDeviceType.iPhone-Duo "$RUNTIME") || {
  echo "RESULT: simctl create failed"; exit 3; }
echo "Created Duo simulator: $UDID"
xcrun simctl bootstatus "$UDID" -b
echo "== Displays =="
xcrun simctl io "$UDID" enumerate | tee duo-artifacts/displays.txt
# Outer display id=1 (1398x2034), inner id=3 (2007x2853) per Xcode 27.1 profile.
xcrun simctl io "$UDID" screenshot --display=1 --mask=black duo-artifacts/duo-outer.png || \
  xcrun simctl io "$UDID" screenshot duo-artifacts/duo-outer.png
xcrun simctl io "$UDID" screenshot --display=3 --mask=black duo-artifacts/duo-inner.png || \
  echo "inner screenshot failed (may need unfolded posture)"
ls -la duo-artifacts/
echo "RESULT: Duo simulator booted on cloud Mac, UDID=$UDID"
