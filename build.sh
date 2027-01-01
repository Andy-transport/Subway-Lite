#!/bin/bash
# Build the Subway Tools IPA on a macOS GitHub Actions runner.
# 1. Assemble the offline web page (downloads map SVG/PDF/JS, inlines SVG)
# 2. Compile the Swift shell with swiftc (no signing -> unsigned IPA)
# 3. Assemble Payload/Subway Tools.app and zip it as an IPA
set -e
cd "$(dirname "$0")"

echo "== 0. select Xcode =="
echo "Installed Xcode versions:"
ls -d /Applications/Xcode*.app 2>/dev/null || echo "(none found)"
# Default order: release Xcode first (27.2 as of 2026-12-15), Beta
# (27.3) only as fallback. TestFlight external review / App Store
# submission reject Beta-Xcode builds, so never prefer the Beta even
# when it is installed on the runner (26A98; supersedes the
# 2026-12-11 "builds use Xcode 27.3" rule for build selection).
# Set METRO_XCODE_VERSION to pin one exact version instead.
if [ -n "$METRO_XCODE_VERSION" ]; then
  XCODE_WANT="$METRO_XCODE_VERSION"
else
  XCODE_WANT="27.2 27.3"
fi
XCODE_SEL=""
for v in $XCODE_WANT; do
  # GitHub runners name it Xcode_27.3.app, Codemagic Xcode-27.3.app.
  CAND=$(ls -d /Applications/Xcode_${v}*.app /Applications/Xcode-${v}*.app 2>/dev/null | head -n 1)
  if [ -n "$CAND" ]; then XCODE_SEL="$CAND"; break; fi
done
if [ "$CI_XCODE_CLOUD" = "TRUE" ]; then
  # Xcode Cloud chooses the toolchain in the workflow environment and
  # custom/build scripts cannot use sudo. Respect that selection via
  # DEVELOPER_DIR (xcrun/xcodebuild honour it), but still refuse an
  # unexpected Xcode version. The workflow must select a release
  # Xcode 27.2 or 27.3; METRO_XCODE_VERSION can pin one exact version.
  if [ -z "$DEVELOPER_DIR" ] && [ -n "$XCODE_SEL" ]; then
    DEVELOPER_DIR="$XCODE_SEL/Contents/Developer"
    export DEVELOPER_DIR
  fi
  echo "Xcode Cloud toolchain (DEVELOPER_DIR=${DEVELOPER_DIR:-<workflow default>})"
  XCODE_ACTUAL=$(xcodebuild -version | head -n 1 | awk '{print $2}')
  case " $XCODE_WANT " in
    *" $XCODE_ACTUAL "*) echo "Xcode Cloud Xcode $XCODE_ACTUAL accepted" ;;
    *)
      echo "ERROR: Xcode Cloud selected Xcode $XCODE_ACTUAL, expected one of [$XCODE_WANT]."
      echo "Set the workflow Environment Xcode version to a release 27.2/27.3 build."
      exit 1
      ;;
  esac
elif [ -n "$XCODE_SEL" ]; then
  echo "Selecting Xcode: $XCODE_SEL"
  sudo xcode-select -s "$XCODE_SEL" || { echo "ERROR: xcode-select failed for $XCODE_SEL"; exit 1; }
else
  echo "ERROR: none of [$XCODE_WANT] found on this runner; refusing to build with another Xcode."
  exit 1
fi
echo "Xcode version:"; xcodebuild -version
echo "iOS SDK version:"; xcrun -sdk iphoneos --show-sdk-version

ROOT="$PWD"

# ---- dSYM + strip (26C74, all four targets) ----
# Every shipped binary is compiled with -gline-tables-only
# -save-temps in its own build/obj-* directory, so the object
# files the Mach-O debug map points at still exist when
# dsymutil runs (a plain one-step swiftc link deletes its temp
# objects and dsymutil then produces a dSYM with no line info).
# Order per target: compile -> (appex MH_APP_EXTENSION_SAFE
# header patch) -> dsymutil -> strip -> post-strip assertions
# -> ad-hoc codesign in step 3d (nested bundles first, main
# binary last; nothing mutates a binary after it is signed, so
# the outer CodeResources seal stays fresh). strip preserves
# LC_UUID, so the dSYM still matches the stripped, signed
# binary that ships.
# dSYMs land in build/dsyms/ — outside Payload/, so they never
# enter the IPA (step 4 zips Payload only; the final gate
# asserts no .dSYM slipped in). CI must archive build/dsyms/
# per build or TestFlight/App Store crash reports for that
# build cannot be symbolicated.
# Failure policy (non-blocking): if dsymutil fails or its
# output is incomplete (missing objects, tiny DWARF), the
# build continues and that binary gets strip -S only (debug
# STABs removed, symbol table kept, so on-device crash logs
# still carry function names). Full strip happens ONLY with a
# verified dSYM in hand.
# make_dsym <binary> <obj-dir> <binary-name> <dsym-path>
make_dsym() {
  _bin="$1"; _objdir="$2"; _name="$3"; _dsym="$4"
  mkdir -p "$(dirname "$_dsym")"
  rm -rf "$_dsym"
  _log="$_dsym.dsymutil.log"
  # Run from the obj dir so debug-map object paths resolve
  # whether the driver recorded them relative or absolute.
  if (cd "$_objdir" && xcrun dsymutil "$ROOT/$_bin" -o "$ROOT/$_dsym") >"$_log" 2>&1 \
     && ! grep -q "unable to open object file" "$_log" \
     && [ -f "$_dsym/Contents/Resources/DWARF/$_name" ] \
     && [ "$(stat -f %z "$_dsym/Contents/Resources/DWARF/$_name")" -gt 16384 ]; then
    cat "$_log"
    echo "dSYM written: $_dsym"
    return 0
  fi
  cat "$_log" || true
  echo "WARNING: dsymutil failed or incomplete for $_bin (see $_log)"
  rm -rf "$_dsym"
  return 1
}
# swiftc -g also drops a .dSYM bundle beside each output binary
# inside Payload/; the archived copy is build/dsyms/, so remove
# the beside-binary one before signing seals the bundle.
remove_beside_dsym() { rm -rf "$1.dSYM"; }
# strip_with_dsym <binary> <obj-dir> <binary-name>
strip_with_dsym() {
  if make_dsym "$1" "$2" "$3" "build/dsyms/$3.dSYM"; then
    xcrun strip "$1" \
      || echo "WARNING: strip failed for $1; shipping it unstripped"
    echo "stripped (dSYM in build/dsyms): $1"
  else
    echo "WARNING: keeping symbol table in $1 (strip -S only) so crash logs stay readable without a dSYM"
    xcrun strip -S "$1" \
      || echo "WARNING: strip -S failed for $1; shipping it unstripped"
  fi
  remove_beside_dsym "$1"
  ls -l "$1"
}

echo "== 1. offline web page =="
cd web
# Per-city line-map download sizes, computed from the actual map
# files (web/map-sizes.json + the MAP_SIZES block in template.html)
# so the Switch City page never shows a stale size.
python3 gen_map_sizes.py
python3 build_offline.py
cd ..

echo "== 2. compile Swift shell =="
rm -rf build
mkdir -p "build/Payload/Subway Tools.app/web"
# ActivityKit is weak-linked: it does not exist on iOS 16.0 (the app's
# deployment target), and every use is guarded `if #available(iOS 16.1, *)`.
# TripAttributes.swift is compiled into the app too, so AppDelegate can
# start/update the Live Activity.
# AppIntents.swift carries the Siri Shortcuts again (26H05, user
# 2026-11-29 — the 26F128 removal is superseded); the const-values
# harvest + metadata processors below register them with Siri.
# Compile strategy (Siri round 6, 2026-11-21): the single
# compile+link invocation that built every shipped IPA (#84-#86).
# The round-5 per-file -primary-file batch compiles failed three
# runs in a row (#87 "cannot specify -o when generating multiple
# output files", #89 "filename AppDelegate.swift used twice", #90
# the #87 error again): with this invocation shape the driver warns
# "save unknown driver flag -primary-file as additional
# swift-frontend flag" — it forwards -primary-file to the frontend
# instead of honouring it, so the batch semantics never engage.
# Do not reintroduce -primary-file here.
mkdir -p build/obj
# Const-extraction protocols list (committed at the repo root as
# Metro_const_extract_protocols.json): Xcode's build system passes
# this list to swiftc via -const-gather-protocols-list whenever
# SWIFT_EMIT_CONST_VALUE_PROTOCOLS is non-empty. Without it the
# harvest below emits NO .swiftconstvalues at all (experiments 1-3,
# 2026-11-21); with it plus the plain-AppIntent declarations the
# harvest produces the real 57 KB file the metadata step consumes.
SWIFT_SOURCES="app/AppDelegate.swift app/WidgetTimetableSync.swift app/UpdateNotesView.swift app/AppIntents.swift app/SearchConditionsViewController.swift app/TrainIcon.swift app/AppearanceView.swift app/LanguageView.swift app/LiveActivity/TripAttributes.swift app/SettingsStore.swift app/SettingsStrings.swift app/ExtraStrings.swift app/SettingsData.swift app/SettingsSeedData.swift app/SettingsViews.swift app/SettingsHosting.swift app/MapStationCard.swift app/StationElevation.swift app/PrivacyGate.swift app/TransferData.swift app/PlanData.swift app/TransferTables.swift app/TransferEngine.swift app/TransferFare.swift app/TransferLabels.swift app/TransferAnchored.swift app/TransferSearch.swift app/TransferView.swift app/TransferHosting.swift app/MeetingPoint.swift app/NativeTabData.swift app/TimetableView.swift app/TimetableHosting.swift app/StationArchive.swift app/StationsSearchView.swift app/StationsSearchHosting.swift app/LineDiagramView.swift app/LineDiagramHosting.swift app/NotesView.swift app/NotesHosting.swift app/RealMapView.swift app/RealMapHosting.swift app/CGoStudioViews.swift app/CGoDesigners.swift app/CGoPictograms.swift app/CGoMainSignView.swift app/CGoWallStaViews.swift app/LiquidGlassSettings.swift app/AdjustableGlass.swift app/SpeedometerView.swift app/TrafficFunctionView.swift app/AIClient.swift app/PhotoExport.swift"
xcrun -sdk iphoneos swiftc -target arm64-apple-ios16.0 -O -parse-as-library -emit-const-values \
  -const-gather-protocols-list Metro_const_extract_protocols.json \
  -module-name Metro -c \
  -framework UIKit -framework WebKit -framework AppIntents -framework CoreSpotlight -framework StoreKit -framework UserNotifications -framework Photos -Xlinker -weak_framework -Xlinker ActivityKit \
  app/AppIntents.swift -o build/obj/AppIntents-harvest.o \
  || echo "WARNING: AppIntents const-values harvest failed; continuing without Siri metadata"
ls -la build/obj/*.swiftconstvalues || echo "WARNING: no .swiftconstvalues produced"
# 26C74: compile inside build/obj-main with -gline-tables-only
# -save-temps so dsymutil can find the objects (see the helper
# comment above); sources/output go absolute for the subshell.
# The const-values harvest above is untouched and remains the
# metadata processor's only input.
mkdir -p build/obj-main
SWIFT_SOURCES_ABS=""
for src in $SWIFT_SOURCES; do SWIFT_SOURCES_ABS="$SWIFT_SOURCES_ABS $ROOT/$src"; done
(cd build/obj-main && xcrun -sdk iphoneos swiftc -target arm64-apple-ios16.0 -O -gline-tables-only -save-temps -parse-as-library -emit-const-values \
  -module-name Metro \
  -framework UIKit -framework WebKit -framework AppIntents -framework CoreSpotlight -framework StoreKit -framework UserNotifications -framework SwiftUI -framework PDFKit -framework Photos -framework PhotosUI -framework WidgetKit -framework LinkPresentation -Xlinker -weak_framework -Xlinker ActivityKit \
  $SWIFT_SOURCES_ABS -o "$ROOT/build/Payload/Subway Tools.app/SubwayLite")
# 26C81: executable renamed Subway Tools -> SubwayLite (process
# name / crash-log header). The .app folder and IPA artifact
# name stay "Subway Tools" so CircleCI artifact paths, nested
# Watch/Widget embedding and the signing pipeline are unchanged;
# Bundle ID (com.SubwayLite.Au) and the subwaymotion:// scheme
# are untouched, so TestFlight upgrades in place.
strip_with_dsym "build/Payload/Subway Tools.app/SubwayLite" build/obj-main "SubwayLite"
test -x "build/Payload/Subway Tools.app/SubwayLite" || { echo "ERROR: SubwayLite executable missing" >&2; exit 1; }
test ! -e "build/Payload/Subway Tools.app/Subway Tools" || { echo "ERROR: old Subway Tools executable still present" >&2; exit 1; }
# The metadata processor locates the module's const values beside the
# binary (Xcode leaves them in the products dir during its run); copy
# any harvested file in for the extraction step; it is removed again
# before packaging (see the rm after the processors below).
find build/obj "build/Payload/Subway Tools.app" -name "*.swiftconstvalues" -exec cp {} "build/Payload/Subway Tools.app/" \; 2>/dev/null || true
ls "build/Payload/Subway Tools.app"/*.swiftconstvalues 2>/dev/null || echo "WARNING: no swiftconstvalues beside the binary"

echo "== 2a. App Intents metadata (Siri Shortcuts discovery) =="
# A raw swiftc build skips Xcode's AppIntents metadata extraction, so
# without this step iOS never registers SubwayToolsShortcuts and the
# Siri shortcuts do not exist on device (user 2026-11-19: still cannot
# use them). Non-fatal on purpose: failures show in the build log and
# the app still builds; the delivered IPA is checked for
# Metadata.appintents.
# Interface (proven 2026-11-21, experiment run #109: the processor
# printed 'Writing Metadata.appintents' and the bundle gained
# Metadata.appintents with version.json + extract.actionsdata):
# Xcode 27.2's appintentsmetadataprocessor does NOT scan directories
# and does NOT take --binary-file/--source-files; its USAGE takes two
# LIST FILES -- --source-file-list and --swift-const-vals-list -- plus
# --toolchain-dir/--sdk-root/--xcode-version. Assemble both lists with
# ABSOLUTE paths (one path per line): the source list is exactly
# SWIFT_SOURCES; the const-vals list is the solo harvest output first,
# plus any other .swiftconstvalues in build/obj, deduped.
ROOT="$PWD"
: > build/obj/e8-sources.txt
for src in $SWIFT_SOURCES; do echo "$ROOT/$src" >> build/obj/e8-sources.txt; done
: > build/obj/e8-constvals.txt
for f in build/obj/*harvest*.swiftconstvalues; do if [ -f "$f" ]; then echo "$ROOT/$f" >> build/obj/e8-constvals.txt; fi; done
for f in build/obj/*.swiftconstvalues; do if [ -f "$f" ]; then grep -qxF "$ROOT/$f" build/obj/e8-constvals.txt || echo "$ROOT/$f" >> build/obj/e8-constvals.txt; fi; done
echo "-- source-file-list (build/obj/e8-sources.txt) --"
cat build/obj/e8-sources.txt
echo "-- swift-const-vals-list (build/obj/e8-constvals.txt) --"
cat build/obj/e8-constvals.txt
# Toolchain dir = two levels up from the tool's bin dir
# (.../XcodeDefault.xctoolchain/usr/bin/<tool> -> .../XcodeDefault.xctoolchain).
TOOL_PATH=$(xcrun -f appintentsmetadataprocessor || true)
TOOLCHAIN_DIR=$(cd "$(dirname "$TOOL_PATH")/../.." 2>/dev/null && pwd || true)
SDK_ROOT=$(xcrun --sdk iphoneos --show-sdk-path)
XCODE_VERSION=$(xcodebuild -version | tail -1 | awk '{print $NF}')
echo "TOOLCHAIN_DIR: $TOOLCHAIN_DIR"
echo "SDK_ROOT: $SDK_ROOT"
echo "XCODE_VERSION: $XCODE_VERSION"
xcrun appintentsmetadataprocessor \
  --output "$ROOT/build/Payload/Subway Tools.app/Metadata.appintents" \
  --toolchain-dir "$TOOLCHAIN_DIR" \
  --module-name Metro \
  --sdk-root "$SDK_ROOT" \
  --xcode-version "$XCODE_VERSION" \
  --platform-family iOS \
  --deployment-target 16.0 \
  --target-triple arm64-apple-ios16.0 \
  --source-file-list "$ROOT/build/obj/e8-sources.txt" \
  --swift-const-vals-list "$ROOT/build/obj/e8-constvals.txt" \
  --force \
  || echo "WARNING: appintentsmetadataprocessor failed - Siri shortcuts will not register"
# CANONICAL LAYOUT FIX (26E113, root cause of the dead Siri rows):
# the processor treats --output as a PARENT directory and writes its
# own Metadata.appintents folder inside it, so the bundle shipped
# Metadata.appintents/Metadata.appintents/extract.actionsdata — one
# level deeper than the path iOS reads
# (<App>.app/Metadata.appintents/extract.actionsdata). Verified by
# unzipping the shipped 26E112 IPA: the actionsdata content was
# complete (all 6 intents + provider), only the path was wrong, so
# the AppShortcutsProvider never registered and the Shortcuts app
# showed no actions for this app. Flatten any nesting NOW (so the NL
# processor below reads the canonical layout) and again after it.
META_DIR="build/Payload/Subway Tools.app/Metadata.appintents"
if [ -d "$META_DIR/Metadata.appintents" ]; then
  cp -R "$META_DIR/Metadata.appintents/." "$META_DIR/"
  rm -rf "$META_DIR/Metadata.appintents"
  echo "flattened nested Metadata.appintents into the canonical layout"
fi
# NL training only tunes phrase recognition; shortcut registration comes
# from Metadata.appintents above. This processor requires
# --extracted-metadata-path (run #81 log: the old --metadata-file /
# --module-name / --bundle-identifier flags are unknown options to it).
mkdir -p build/nl-training-temp
xcrun appintentsnltrainingprocessor \
  --extracted-metadata-path "build/Payload/Subway Tools.app/Metadata.appintents" \
  --infoplist-path app/Info.plist \
  --temp-dir-path build/nl-training-temp \
  --output "build/Payload/Subway Tools.app/Metadata.appintents" \
  || echo "WARNING: appintentsnltrainingprocessor failed - Siri phrases will not train"
ls -la "build/Payload/Subway Tools.app/Metadata.appintents" || true
# Flatten again (the NL processor may re-nest its output), then FAIL
# THE BUILD if the canonical files or any intent are missing — never
# ship silently-broken Siri again (the pre-26E113 flow only warned,
# which is how the broken layout shipped for weeks).
if [ -d "$META_DIR/Metadata.appintents" ]; then
  cp -R "$META_DIR/Metadata.appintents/." "$META_DIR/"
  rm -rf "$META_DIR/Metadata.appintents"
  echo "flattened nested Metadata.appintents (post NL training)"
fi
if [ ! -f "$META_DIR/extract.actionsdata" ] || [ ! -f "$META_DIR/version.json" ]; then
  echo "ERROR: App Intents metadata missing at canonical path $META_DIR (extract.actionsdata / version.json)" >&2
  exit 1
fi
for t in OpenSubwayToolsIntent FirstTrainIntent LastTrainIntent LastTrainAlertIntent NextTrainArrivalIntent PlanRouteIntent PlanViaRouteIntent NearestStationIntent TimetableIntent OpenLineMapIntent SubwayToolsShortcuts; do
  grep -q "$t" "$META_DIR/extract.actionsdata" || { echo "ERROR: $t missing from extract.actionsdata" >&2; exit 1; }
done
# The Shortcuts-app library lists the provider's autoShortcuts, not
# every action: an intent can be present as an action yet missing
# from the library (LastTrainAlertIntent was, 2026-12-06..12-12,
# after the 10-entry cap forced it out). Parse the metadata and
# FAIL if any of the 10 in-app Siri rows lacks a library entry.
python3 - "$META_DIR/extract.actionsdata" <<'PYEOF' || { echo "ERROR: Shortcuts library (autoShortcuts) incomplete in extract.actionsdata" >&2; exit 1; }
import json, sys
d = json.load(open(sys.argv[1], encoding="utf-8"))
have = [a.get("actionIdentifier") for a in d.get("autoShortcuts", [])]
want = ["OpenSubwayToolsIntent", "FirstTrainIntent", "LastTrainIntent",
        "LastTrainAlertIntent", "NextTrainArrivalIntent", "PlanRouteIntent",
        "PlanViaRouteIntent", "NearestStationIntent", "TimetableIntent",
        "OpenLineMapIntent"]
missing = [w for w in want if w not in have]
print("autoShortcuts in library:", have)
if missing:
    print("MISSING from Shortcuts library:", missing)
    sys.exit(1)
PYEOF
echo "App Intents metadata verified at canonical path (10 intents + provider + 10 library shortcuts)"
# The const-values file was build-time input for the extraction step
# only; it is not part of the app bundle Xcode would ship.
rm -f "build/Payload/Subway Tools.app"/*.swiftconstvalues

echo "== 2b. Live Activity widget extension (LiveActivityWidget.appex) =="
# Re-enabled for the separate appex test package (user 2026-11-29):
# compile the WidgetKit extension with -application-extension AND
# -Xlinker -application_extension, and embed it under PlugIns/ so
# AppDelegate's Activity.request() has a real Dynamic Island / Lock
# Screen UI. TripAttributes.swift is compiled into BOTH binaries.
# Compatibility rules kept: no push entitlement, and AppDelegate
# still requests activities with pushType: nil. (App Group
# group.com.SubwayLite.Au added 2026-12-02 for the in-app
# widget station pick — see step 3d; the widget falls back to its
# own defaults when a re-signing tool strips the group.)
APPEX_DIR="build/Payload/Subway Tools.app/PlugIns/LiveActivityWidget.appex"
mkdir -p "$APPEX_DIR"
# CRITICAL: the appex MUST compile TripAttributes.swift under the SAME
# module name as the app ("Metro"). ActivityKit matches the app's
# Activity<TripAttributes> to the extension's ActivityConfiguration by
# the module-qualified type name (Metro.TripAttributes); when the
# appex used its own module name (LiveActivityWidget.TripAttributes)
# the activity started but the island rendered completely blank on
# iOS 27 (user device, 2026-11-29). Do not rename this back.
# CRITICAL: swiftc's -application-extension is a FRONTEND-only flag
# (extension-safe API checking); it does NOT set the Mach-O
# MH_APP_EXTENSION_SAFE bit. That bit is set by ld64's
# -application_extension, which Xcode passes at link time but a raw
# swiftc invocation must pass explicitly via -Xlinker. Without the
# bit the system refuses to launch the extension process at all:
# Activity.request succeeds and the island appears, but the
# extension never runs and the island stays blank (user device,
# 2026-11-29, second blank-island round; the shipped appex binary
# had flags 0x00200085 — no 0x02000000). Do not drop the -Xlinker.
# CRITICAL: the appex entry point MUST be _NSExtensionMain, which is
# what Xcode links app extensions with. A raw swiftc build enters via
# the Swift @main-generated _main instead; WidgetBundle.main() then
# runs on the bare main thread before the main dispatch queue is
# serviced, so the Swift concurrency runtime does not treat the
# MainActor executor as current and ExtensionFoundation's
# _EXRunningExtension._shared init traps in MainActor.assumeIsolated
# (EXC_BREAKPOINT at launch, user device .ips 2026-11-29). Entering
# via _NSExtensionMain lets ExtensionFoundation set up the extension
# host/main-queue context first and then invoke the @main type.
# Do not drop the -e.
# Legacy INIntent widget configuration (2026-12-02): the
# SelectWidgetStation intent code is HAND-WRITTEN and checked
# in at app/LiveActivity/SelectWidgetStationIntent.swift (the
# intentscompiler-equivalent output for
# WidgetConfig.intentdefinition). Build #243 proved this CI
# runner's Xcode has no intentscompiler ("unable to find
# utility intentscompiler"), so generating at build time is
# impossible here; the checked-in file is compiled into BOTH
# the widget appex below (IntentConfiguration) and the
# separate WidgetIntents.appex (INExtension options handler,
# step 2d), and joins the 2c const-values harvest.
# 26C74: -gline-tables-only -save-temps in a dedicated obj dir
# for dsymutil+strip below (obj-widget stays the 2c harvest's).
WIDGET_SOURCES="app/LiveActivity/TripAttributes.swift app/LiveActivity/LiveActivityWidget.swift app/LiveActivity/WidgetData.swift app/LiveActivity/FirstLastTrainWidget.swift app/LiveActivity/FirstLastConfigurableWidget.swift app/LiveActivity/SelectWidgetStationIntent.swift"
WIDGET_SOURCES_ABS=""
for src in $WIDGET_SOURCES; do WIDGET_SOURCES_ABS="$WIDGET_SOURCES_ABS $ROOT/$src"; done
mkdir -p build/obj-widget-link
(cd build/obj-widget-link && xcrun -sdk iphoneos swiftc -target arm64-apple-ios16.1 -O -gline-tables-only -save-temps -parse-as-library -application-extension \
  -Xlinker -application_extension \
  -Xlinker -e -Xlinker _NSExtensionMain \
  -module-name Metro \
  -framework SwiftUI -framework WidgetKit -framework ActivityKit -framework AppIntents -framework Intents \
  $WIDGET_SOURCES_ABS \
  -o "$ROOT/$APPEX_DIR/LiveActivityWidget")
cp app/LiveActivity/LiveActivity-Info.plist "$APPEX_DIR/Info.plist"
# Dedup: appex manifest is byte-identical to the app one; single source.
cp app/PrivacyInfo.xcprivacy "$APPEX_DIR/PrivacyInfo.xcprivacy"
# The system reads the intent definition (parameter display
# names, dynamic-enumeration flags) from the widget appex
# bundle to render the long-press edit panel; Xcode copies
# the .intentdefinition into the target bundle, and build.sh
# replaces the Xcode build, so copy it here too.
cp app/LiveActivity/WidgetConfig.intentdefinition "$APPEX_DIR/"
chmod +x "$APPEX_DIR/LiveActivityWidget"
test -f "$APPEX_DIR/LiveActivityWidget" || { echo "ERROR: LiveActivityWidget.appex binary missing" >&2; exit 1; }
test -f "$APPEX_DIR/Info.plist" || { echo "ERROR: LiveActivityWidget.appex Info.plist missing" >&2; exit 1; }
test -f "$APPEX_DIR/WidgetConfig.intentdefinition" || { echo "ERROR: widget appex intentdefinition missing - edit panel would have no parameter metadata" >&2; exit 1; }
# CI #196 proved -Xlinker -application_extension alone does NOT set
# the bit with this toolchain (flags stayed 0x00200085 — swiftc/ld did
# not propagate it). The code IS compiled with -application-extension
# frontend checking above, so set MH_APP_EXTENSION_SAFE directly in
# the Mach-O header after linking; the assertion below then verifies.
python3 - "$APPEX_DIR/LiveActivityWidget" <<'PYEOF'
import struct, sys
path = sys.argv[1]
with open(path, "r+b") as f:
    header = f.read(32)
    magic, = struct.unpack("<I", header[:4])
    if magic != 0xFEEDFACF:
        sys.exit("ERROR: appex binary is not a 64-bit Mach-O (magic %#x)" % magic)
    flags, = struct.unpack("<I", header[24:28])
    if not flags & 0x02000000:
        f.seek(24)
        f.write(struct.pack("<I", flags | 0x02000000))
        print("set MH_APP_EXTENSION_SAFE on appex binary (flags %#010x -> %#010x)" % (flags, flags | 0x02000000))
PYEOF
# 26C74: dsymutil + strip AFTER the header patch above and
# BEFORE the assertions below, so the flag/entry checks verify
# the exact binary that ships (strip must not clear
# MH_APP_EXTENSION_SAFE or drop the _NSExtensionMain undefined
# symbol; if it ever does, this build fails here, not on
# device). Signing still happens later, in step 3d.
strip_with_dsym "$APPEX_DIR/LiveActivityWidget" build/obj-widget-link LiveActivityWidget
# FAIL THE BUILD if the appex binary is not marked app-extension-safe
# (MH_APP_EXTENSION_SAFE, 0x02000000 in the Mach-O header flags):
# without it the system never launches the extension and the island
# renders blank while Activity.request still reports success — the
# exact silent failure shipped before this check existed.
python3 - "$APPEX_DIR/LiveActivityWidget" <<'PYEOF'
import struct, sys
with open(sys.argv[1], "rb") as f:
    header = f.read(32)
magic, = struct.unpack("<I", header[:4])
if magic != 0xFEEDFACF:
    sys.exit("ERROR: appex binary is not a 64-bit Mach-O (magic %#x)" % magic)
flags, = struct.unpack("<I", header[24:28])
if not flags & 0x02000000:
    sys.exit("ERROR: appex binary lacks MH_APP_EXTENSION_SAFE (flags %#010x); the system will refuse to launch the extension" % flags)
print("appex binary is app-extension-safe (flags %#010x)" % flags)
PYEOF
# FAIL THE BUILD if the appex binary does not reference
# _NSExtensionMain: without it as the entry point the extension
# crashes at launch in MainActor.assumeIsolated (see the CRITICAL
# comment above the swiftc invocation).
python3 - "$APPEX_DIR/LiveActivityWidget" <<'PYEOF'
import sys
with open(sys.argv[1], "rb") as f:
    data = f.read()
if b"_NSExtensionMain" not in data:
    sys.exit("ERROR: appex binary lacks _NSExtensionMain entry point; ExtensionFoundation will crash at launch")
print("appex binary references _NSExtensionMain entry point")
PYEOF
plutil -lint "$APPEX_DIR/Info.plist"
plutil -extract CFBundleIdentifier raw "$APPEX_DIR/Info.plist"
plutil -extract NSExtension.NSExtensionPointIdentifier raw "$APPEX_DIR/Info.plist"

echo "== 2c. Widget button intent metadata (appex) =="
# The first/last-train widget (FirstLastTrainWidget.swift)
# carries ONE AppIntent defined in the EXTENSION: the
# 上一站/下一站 button intent (StaticStationStepIntent).
# (The configuration intent SelectStationNameIntent — a
# single String parameter, added 2026-12-01 after the
# entity-based configurable widget was removed the same day
# for never receiving its timeline — was itself removed
# 2026-12-02: the AppIntentConfiguration form also tested
# grey on device #240, same reconstruction stall; the
# widget is pure StaticConfiguration again.) iOS drives the
# button intent from the appex's own Metadata.appintents,
# which a raw swiftc build does not produce — same gap
# section 2a fills for the app. Without it the widget still
# appears in the gallery (WidgetBundle registration lives
# in the binary), but the buttons cannot run their intent.
#
# Why #198 produced nothing: the old harvest was a multi-file LINK
# invocation (no -c), unlike 2a's proven solo `-c` harvest whose
# .swiftconstvalues lands beside the .o. A link-mode batch compile
# keeps intermediates in a temp dir, and the old
# `build/obj/*.swiftconstvalues` glob in any case mixed in 2a's
# leftover AppIntents-harvest.swiftconstvalues — feeding the
# processor the appex source list with the APP's const values,
# which it rejects. Fix, mirroring 2a: `-c` compile (no -o, so no
# #87 multi-output error) of all four appex sources as one module
# (cross-file references resolve) inside a dedicated directory,
# and list ONLY that directory's .swiftconstvalues.
mkdir -p build/obj-widget
# FirstLastConfigurableWidget.swift (2026-12-02, INIntent route)
# joins the harvest because LiveActivityWidget.swift's bundle
# now references it; the hand-written intent code
# (SelectWidgetStationIntent.swift, replacing intentscompiler
# output — see 2b) joins too or the harvest compile cannot
# type-check either file.
# WIDGET_SOURCES / WIDGET_SOURCES_ABS are defined in 2b.
(cd build/obj-widget && xcrun -sdk iphoneos swiftc -target arm64-apple-ios16.1 -O -parse-as-library -application-extension -emit-const-values \
  -const-gather-protocols-list "$ROOT/Metro_const_extract_protocols.json" \
  -module-name Metro -c \
  -framework SwiftUI -framework WidgetKit -framework ActivityKit -framework AppIntents -framework Intents \
  $WIDGET_SOURCES_ABS) \
  || echo "WARNING: widget const-values harvest failed; widget metadata will not register"
ls -la build/obj-widget/*.swiftconstvalues || { echo "ERROR: widget const-values harvest produced no .swiftconstvalues in build/obj-widget" >&2; exit 1; }
: > build/obj/widget-sources.txt
for src in $WIDGET_SOURCES; do echo "$ROOT/$src" >> build/obj/widget-sources.txt; done
: > build/obj/widget-constvals.txt
for f in build/obj-widget/*.swiftconstvalues; do if [ -f "$f" ]; then echo "$ROOT/$f" >> build/obj/widget-constvals.txt; fi; done
echo "-- widget source-file-list (build/obj/widget-sources.txt) --"
cat build/obj/widget-sources.txt
echo "-- widget swift-const-vals-list (build/obj/widget-constvals.txt) --"
cat build/obj/widget-constvals.txt
# Mirror 2a: the processor locates the module's const values beside
# the binary; copy the widget harvest in for the extraction step
# (removed again by the rm at the end of this section).
cp build/obj-widget/*.swiftconstvalues "$APPEX_DIR/"
xcrun appintentsmetadataprocessor \
  --output "$ROOT/$APPEX_DIR/Metadata.appintents" \
  --toolchain-dir "$TOOLCHAIN_DIR" \
  --module-name Metro \
  --sdk-root "$SDK_ROOT" \
  --xcode-version "$XCODE_VERSION" \
  --platform-family iOS \
  --deployment-target 16.1 \
  --target-triple arm64-apple-ios16.1 \
  --source-file-list "$ROOT/build/obj/widget-sources.txt" \
  --swift-const-vals-list "$ROOT/build/obj/widget-constvals.txt" \
  --force \
  || echo "WARNING: widget appintentsmetadataprocessor failed - widget App Intents (station-step buttons) will not register"
WIDGET_META_DIR="$APPEX_DIR/Metadata.appintents"
if [ -d "$WIDGET_META_DIR/Metadata.appintents" ]; then
  cp -R "$WIDGET_META_DIR/Metadata.appintents/." "$WIDGET_META_DIR/"
  rm -rf "$WIDGET_META_DIR/Metadata.appintents"
  echo "flattened nested appex Metadata.appintents into the canonical layout"
fi
ls -la "$WIDGET_META_DIR" || true
# FAIL THE BUILD if the canonical metadata is missing or lacks the
# widget intent — never ship a placeholder-only widget again (the
# old warn-only flow is how #198 shipped broken; mirrors 2a's
# canonical check for the app).
if [ ! -f "$WIDGET_META_DIR/extract.actionsdata" ] || [ ! -f "$WIDGET_META_DIR/version.json" ]; then
  echo "ERROR: widget App Intents metadata missing at canonical path $WIDGET_META_DIR (extract.actionsdata / version.json)" >&2
  exit 1
fi
grep -q "StaticStationStepIntent" "$WIDGET_META_DIR/extract.actionsdata" || { echo "ERROR: StaticStationStepIntent missing from appex extract.actionsdata" >&2; exit 1; }
echo "widget App Intents metadata verified at canonical path (StaticStationStepIntent)"
rm -f "$APPEX_DIR"/*.swiftconstvalues

echo "== 2d. Widget intents extension (legacy INIntent options handler) =="
# The SelectWidgetStation intent's edit-panel options are served
# by an INExtension handler (IntentHandler.swift), which needs
# its OWN appex: the widget appex's principal class is the
# @main WidgetBundle, and IntentsSupported only routes through
# the com.apple.intents-service extension point. Same compile
# recipe as 2b (module Metro so the principal class resolves
# as Metro.IntentHandler; -application-extension frontend flag
# + post-link MH_APP_EXTENSION_SAFE patch; _NSExtensionMain
# entry). Sources are deliberately minimal: the handler, the
# index-only data reader (WidgetIntentData.swift — WidgetData
# would drag SwiftUI/WidgetKit in via NextTrainEstimate), and
# the hand-written intent code from 2b. timetable/index.json is
# copied in step 3b next to the widget appex copy.
INTENTS_APPEX_DIR="build/Payload/Subway Tools.app/PlugIns/WidgetIntents.appex"
mkdir -p "$INTENTS_APPEX_DIR"
# 26C74: same dsymutil+strip recipe as 2b (own obj dir).
INTENTS_SOURCES="app/LiveActivity/IntentHandler.swift app/LiveActivity/WidgetIntentData.swift app/LiveActivity/SelectWidgetStationIntent.swift"
INTENTS_SOURCES_ABS=""
for src in $INTENTS_SOURCES; do INTENTS_SOURCES_ABS="$INTENTS_SOURCES_ABS $ROOT/$src"; done
mkdir -p build/obj-intents
(cd build/obj-intents && xcrun -sdk iphoneos swiftc -target arm64-apple-ios16.1 -O -gline-tables-only -save-temps -parse-as-library -application-extension \
  -Xlinker -application_extension \
  -Xlinker -e -Xlinker _NSExtensionMain \
  -module-name Metro \
  -framework Intents -framework Foundation \
  $INTENTS_SOURCES_ABS \
  -o "$ROOT/$INTENTS_APPEX_DIR/WidgetIntents")
cp app/LiveActivity/WidgetIntents-Info.plist "$INTENTS_APPEX_DIR/Info.plist"
cp app/LiveActivity/WidgetIntents-PrivacyInfo.xcprivacy "$INTENTS_APPEX_DIR/PrivacyInfo.xcprivacy"
# Same intent definition as the widget appex (see 2b): the
# options handler's intent metadata rides in this bundle too.
cp app/LiveActivity/WidgetConfig.intentdefinition "$INTENTS_APPEX_DIR/"
chmod +x "$INTENTS_APPEX_DIR/WidgetIntents"
test -f "$INTENTS_APPEX_DIR/WidgetIntents" || { echo "ERROR: WidgetIntents.appex binary missing" >&2; exit 1; }
test -f "$INTENTS_APPEX_DIR/Info.plist" || { echo "ERROR: WidgetIntents.appex Info.plist missing" >&2; exit 1; }
test -f "$INTENTS_APPEX_DIR/WidgetConfig.intentdefinition" || { echo "ERROR: WidgetIntents.appex intentdefinition missing" >&2; exit 1; }
python3 - "$INTENTS_APPEX_DIR/WidgetIntents" <<'PYEOF'
import struct, sys
path = sys.argv[1]
with open(path, "r+b") as f:
    header = f.read(32)
    magic, = struct.unpack("<I", header[:4])
    if magic != 0xFEEDFACF:
        sys.exit("ERROR: intents appex binary is not a 64-bit Mach-O (magic %#x)" % magic)
    flags, = struct.unpack("<I", header[24:28])
    if not flags & 0x02000000:
        f.seek(24)
        f.write(struct.pack("<I", flags | 0x02000000))
        print("set MH_APP_EXTENSION_SAFE on intents appex binary (flags %#010x -> %#010x)" % (flags, flags | 0x02000000))
PYEOF
# 26C74: dsymutil + strip after the header patch, before the
# assertions below verify the shipped binary (see 2b).
strip_with_dsym "$INTENTS_APPEX_DIR/WidgetIntents" build/obj-intents WidgetIntents
python3 - "$INTENTS_APPEX_DIR/WidgetIntents" <<'PYEOF'
import struct, sys
with open(sys.argv[1], "rb") as f:
    header = f.read(32)
magic, = struct.unpack("<I", header[:4])
if magic != 0xFEEDFACF:
    sys.exit("ERROR: intents appex binary is not a 64-bit Mach-O (magic %#x)" % magic)
flags, = struct.unpack("<I", header[24:28])
if not flags & 0x02000000:
    sys.exit("ERROR: intents appex binary lacks MH_APP_EXTENSION_SAFE (flags %#010x); the system will refuse to launch the extension" % flags)
print("intents appex binary is app-extension-safe (flags %#010x)" % flags)
PYEOF
python3 - "$INTENTS_APPEX_DIR/WidgetIntents" <<'PYEOF'
import sys
with open(sys.argv[1], "rb") as f:
    data = f.read()
if b"_NSExtensionMain" not in data:
    sys.exit("ERROR: intents appex binary lacks _NSExtensionMain entry point; ExtensionFoundation will crash at launch")
print("intents appex binary references _NSExtensionMain entry point")
PYEOF
plutil -lint "$INTENTS_APPEX_DIR/Info.plist"
plutil -extract CFBundleIdentifier raw "$INTENTS_APPEX_DIR/Info.plist"
plutil -extract NSExtension.NSExtensionPointIdentifier raw "$INTENTS_APPEX_DIR/Info.plist"
plutil -extract NSExtension.NSExtensionPrincipalClass raw "$INTENTS_APPEX_DIR/Info.plist"

echo "== 2e. Watch companion app (Watch/Subway Lite Watch.app) =="
# watchOS companion (user 2026-12-09 「加入」Watch 版）: a
# single-target SwiftUI watch app embedded at
# Subway Tools.app/Watch/, the location iOS installs the
# companion from. Bundle id com.SubwayLite.Au.watchkitapp,
# WKCompanionAppBundleIdentifier points back at the iPhone
# app; version/build MUST match the iPhone app's (bump all
# FOUR Info.plists together now). Sources: the watch UI plus
# WidgetData.swift unchanged (Foundation-only data layer the
# widget already uses; its NextTrainEstimate type is mirrored
# in WatchApp.swift because the original lives in the
# WidgetKit-importing FirstLastTrainWidget.swift).
# Two slices lipo'd together: arm64_32 (Series 4-8 / SE) and
# arm64 (Series 9+ / Ultra 2, watchOS 10+). Deployment
# target watchOS 10.0. Timetable + latlng data copies land
# in step 3b (they need the generated timetable/index.json);
# the icon catalog compiles in step 3a; ad-hoc signing with
# the App Group entitlements happens in step 3d.
WATCH_DIR="build/Payload/Subway Tools.app/Watch/Subway Lite Watch.app"
mkdir -p "$WATCH_DIR" build/obj-watch
# 26C74: per-arch obj dirs (the two slices' saved objects share
# basenames and must not overwrite each other before dsymutil).
WATCH_SOURCES_ABS="$ROOT/app/Watch/WatchApp.swift $ROOT/app/LiveActivity/WidgetData.swift"
for arch in arm64_32 arm64; do
  mkdir -p "build/obj-watch-$arch"
  (cd "build/obj-watch-$arch" && xcrun -sdk watchos swiftc -target ${arch}-apple-watchos10.0 -O -gline-tables-only -save-temps -parse-as-library \
    -module-name MetroWatch \
    -framework SwiftUI -framework CoreLocation -framework Foundation \
    $WATCH_SOURCES_ABS \
    -o "$ROOT/build/obj-watch/Subway Lite Watch-$arch")
done
xcrun lipo -create "build/obj-watch/Subway Lite Watch-arm64_32" \
  "build/obj-watch/Subway Lite Watch-arm64" \
  -o "$WATCH_DIR/Subway Lite Watch"
chmod +x "$WATCH_DIR/Subway Lite Watch"
# 26C74: dsymutil each slice from its own obj dir, lipo the
# DWARF files into one fat dSYM bundle, then strip the fat
# binary (strip handles both slices). Any failure along the
# way is non-blocking: strip -S only, symbol table kept.
WATCH_DSYM_OK=1
for arch in arm64_32 arm64; do
  make_dsym "build/obj-watch/Subway Lite Watch-$arch" "build/obj-watch-$arch" \
    "Subway Lite Watch-$arch" "build/dsyms/slices/Subway Lite Watch-$arch.dSYM" \
    || WATCH_DSYM_OK=0
done
WATCH_DSYM="build/dsyms/Subway Lite Watch.dSYM"
rm -rf "$WATCH_DSYM"
if [ "$WATCH_DSYM_OK" = "1" ]; then
  mkdir -p "$WATCH_DSYM/Contents/Resources/DWARF"
  cp "build/dsyms/slices/Subway Lite Watch-arm64.dSYM/Contents/Info.plist" \
     "$WATCH_DSYM/Contents/Info.plist" || WATCH_DSYM_OK=0
  xcrun lipo -create \
    "build/dsyms/slices/Subway Lite Watch-arm64_32.dSYM/Contents/Resources/DWARF/Subway Lite Watch-arm64_32" \
    "build/dsyms/slices/Subway Lite Watch-arm64.dSYM/Contents/Resources/DWARF/Subway Lite Watch-arm64" \
    -o "$WATCH_DSYM/Contents/Resources/DWARF/Subway Lite Watch" \
    || WATCH_DSYM_OK=0
fi
if [ "$WATCH_DSYM_OK" = "1" ]; then
  echo "dSYM written: $WATCH_DSYM"
  xcrun strip "$WATCH_DIR/Subway Lite Watch" \
    || echo "WARNING: strip failed for Watch binary; shipping it unstripped"
  echo "stripped (dSYM in build/dsyms): $WATCH_DIR/Subway Lite Watch"
else
  echo "WARNING: Watch dSYM incomplete; keeping symbol table (strip -S only)"
  rm -rf "$WATCH_DSYM"
  xcrun strip -S "$WATCH_DIR/Subway Lite Watch" \
    || echo "WARNING: strip -S failed for Watch binary; shipping it unstripped"
fi
ls -l "$WATCH_DIR/Subway Lite Watch"
ls -la build/dsyms || true
cp app/Watch/Watch-Info.plist "$WATCH_DIR/Info.plist"
cp app/Watch/PrivacyInfo.xcprivacy "$WATCH_DIR/PrivacyInfo.xcprivacy"
cp -r app/Watch/zh-Hans.lproj app/Watch/zh-Hant.lproj app/Watch/en.lproj "$WATCH_DIR/"
test -f "$WATCH_DIR/Subway Lite Watch" || { echo "ERROR: Watch app binary missing" >&2; exit 1; }
test -f "$WATCH_DIR/Info.plist" || { echo "ERROR: Watch app Info.plist missing" >&2; exit 1; }
xcrun lipo -info "$WATCH_DIR/Subway Lite Watch"
plutil -lint "$WATCH_DIR/Info.plist"
plutil -extract CFBundleIdentifier raw "$WATCH_DIR/Info.plist"
plutil -extract WKCompanionAppBundleIdentifier raw "$WATCH_DIR/Info.plist"
# Version parity: iOS refuses a companion whose version/build
# differs from the iPhone app's, so fail here instead of on
# the user's wrist.
WATCH_VER=$(plutil -extract CFBundleShortVersionString raw "$WATCH_DIR/Info.plist")
WATCH_BUILD=$(plutil -extract CFBundleVersion raw "$WATCH_DIR/Info.plist")
APP_VER=$(plutil -extract CFBundleShortVersionString raw app/Info.plist)
APP_BUILD=$(plutil -extract CFBundleVersion raw app/Info.plist)
if [ "$WATCH_VER" != "$APP_VER" ] || [ "$WATCH_BUILD" != "$APP_BUILD" ]; then
  echo "ERROR: Watch version $WATCH_VER/$WATCH_BUILD != app version $APP_VER/$APP_BUILD (bump all four Info.plists together)" >&2
  exit 1
fi
echo "Watch version parity verified: $WATCH_VER/$WATCH_BUILD"

echo "== 3. bundle resources =="
cp app/Info.plist "build/Payload/Subway Tools.app/Info.plist"
# App Store/TestFlight validation keys Xcode normally injects into
# every generated Info.plist (26A97/26A98): MinimumOSVersion,
# DTPlatformName and CFBundleSupportedPlatforms on the app, both
# extensions and the Watch app; extensions also declare
# UIRequiredDeviceCapabilities arm64. This is a hand-assembled
# bundle (raw swiftc, no Xcode build system), so also inject the
# DT* build keys Xcode would stamp -- DTXcode, DTXcodeBuild,
# DTSDKName, DTSDKBuild, DTCompiler (plus DTPlatformVersion /
# DTPlatformBuild) -- derived from the ACTUAL selected Xcode/SDK,
# never hardcoded: with a release Xcode (27.2 / build 27B52 /
# iphoneos27.2) Apple must not read the upload as a Beta-Xcode
# build, which external TestFlight review rejects. Main app also
# declares ITSAppUsesNonExemptEncryption=false (export compliance:
# no non-exempt encryption) so uploads skip that question. Set
# them here on the generated copies (source plists carry the
# static ones too) and fail the build if any is missing/wrong,
# instead of at upload time.
DT_XCODE_VER=$(xcodebuild -version | head -n 1 | awk '{print $2}')
DT_XCODE_BUILD=$(xcodebuild -version | tail -n 1 | awk '{print $NF}')
DT_IOS_SDK_VER=$(xcrun -sdk iphoneos --show-sdk-version)
DT_IOS_SDK_BUILD=$(xcrun -sdk iphoneos --show-sdk-build-version)
DT_WATCH_SDK_VER=$(xcrun -sdk watchos --show-sdk-version)
DT_WATCH_SDK_BUILD=$(xcrun -sdk watchos --show-sdk-build-version)
echo "DT keys: Xcode $DT_XCODE_VER ($DT_XCODE_BUILD), iphoneos$DT_IOS_SDK_VER ($DT_IOS_SDK_BUILD), watchos$DT_WATCH_SDK_VER ($DT_WATCH_SDK_BUILD)"
DT_XCODE_VER="$DT_XCODE_VER" DT_XCODE_BUILD="$DT_XCODE_BUILD" \
DT_IOS_SDK_VER="$DT_IOS_SDK_VER" DT_IOS_SDK_BUILD="$DT_IOS_SDK_BUILD" \
DT_WATCH_SDK_VER="$DT_WATCH_SDK_VER" DT_WATCH_SDK_BUILD="$DT_WATCH_SDK_BUILD" \
python3 - "build/Payload/Subway Tools.app/Info.plist" "$APPEX_DIR/Info.plist" "$INTENTS_APPEX_DIR/Info.plist" "$WATCH_DIR/Info.plist" <<'PYEOF'
import os, plistlib, sys
xcode_ver = os.environ["DT_XCODE_VER"]          # e.g. 27.2
xcode_build = os.environ["DT_XCODE_BUILD"]      # e.g. 27B52
parts = [int(x) for x in xcode_ver.split(".")]
# Xcode stamps DTXcode as major*100 + minor*10 (+patch): 27.2 -> 2720.
dt_xcode = str(parts[0] * 100 + (parts[1] * 10 if len(parts) > 1 else 0)
                + (parts[2] if len(parts) > 2 else 0))
ios = (os.environ["DT_IOS_SDK_VER"], os.environ["DT_IOS_SDK_BUILD"])
watch = (os.environ["DT_WATCH_SDK_VER"], os.environ["DT_WATCH_SDK_BUILD"])
# (minimum, platform, supported, caps, sdk)
specs = [
    ("16.0", "iphoneos", ["iPhoneOS"], None, ios),
    ("16.1", "iphoneos", ["iPhoneOS"], ["arm64"], ios),
    ("16.1", "iphoneos", ["iPhoneOS"], ["arm64"], ios),
    ("10.0", "watchos", ["WatchOS"], None, watch),
]
for index, (path, (minimum, platform, supported, caps, (sdk_ver, sdk_build))) in enumerate(zip(sys.argv[1:], specs)):
    with open(path, "rb") as f:
        info = plistlib.load(f)
    info["MinimumOSVersion"] = minimum
    info["DTPlatformName"] = platform
    info["CFBundleSupportedPlatforms"] = supported
    info["DTXcode"] = dt_xcode
    info["DTXcodeBuild"] = xcode_build
    info["DTSDKName"] = platform + sdk_ver
    info["DTSDKBuild"] = sdk_build
    info["DTCompiler"] = "com.apple.compilers.llvm.clang.1_0"
    info["DTPlatformVersion"] = sdk_ver
    info["DTPlatformBuild"] = sdk_build
    if caps is not None:
        info["UIRequiredDeviceCapabilities"] = caps
    if index == 0:
        info["ITSAppUsesNonExemptEncryption"] = False
    with open(path, "wb") as f:
        plistlib.dump(info, f, sort_keys=True)
    with open(path, "rb") as f:
        check = plistlib.load(f)
    assert check["MinimumOSVersion"] == minimum, path
    assert check["DTPlatformName"] == platform, path
    assert check["CFBundleSupportedPlatforms"] == supported, path
    assert check["DTXcode"] == dt_xcode, path
    assert check["DTXcodeBuild"] == xcode_build, path
    assert check["DTSDKName"] == platform + sdk_ver, path
    assert check["DTSDKBuild"] == sdk_build, path
    assert check["DTCompiler"] == "com.apple.compilers.llvm.clang.1_0", path
    assert check["DTPlatformVersion"] == sdk_ver, path
    assert check["DTPlatformBuild"] == sdk_build, path
    if caps is not None:
        assert check["UIRequiredDeviceCapabilities"] == caps, path
    if index == 0:
        assert check["ITSAppUsesNonExemptEncryption"] is False, path
    print("Info.plist platform/DT keys verified:", path, minimum,
          check["DTSDKName"], "DTXcode", dt_xcode, xcode_build, caps or "")
PYEOF
# Privacy manifest (App Store required-reason API declaration):
# UserDefaults only — CA92.1 (own defaults) + 1C8F.1 (App Group
# shared with the widget extensions). No tracking, no collected
# data types. Each bundle (app / both appex / Watch) carries its
# own PrivacyInfo.xcprivacy; fail the build if any is missing.
cp app/PrivacyInfo.xcprivacy "build/Payload/Subway Tools.app/PrivacyInfo.xcprivacy"
# 车站通长 diagram fonts (user 2026-12-13): 思源黑体 subset
# (Noto Sans CJK SC, SIL OFL 1.1, renamed QingMetroSansSC)
# for Chinese; Arial is a system font called by name, never
# bundled. Stored as .b64 (push connector cannot push
# binaries), decoded here like the icon files; OFL.txt ships
# in the bundle as the licence requires.
python3 -c "import base64; open('build/Payload/Subway Tools.app/DiagramSans-Regular.otf','wb').write(base64.b64decode(open('app/diagram-font-regular.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/DiagramSans-Bold.otf','wb').write(base64.b64decode(open('app/diagram-font-bold.b64').read()))"
cp app/fonts/OFL.txt "build/Payload/Subway Tools.app/DiagramSans-OFL.txt"
test -s "build/Payload/Subway Tools.app/DiagramSans-Regular.otf" || { echo "ERROR: DiagramSans-Regular.otf missing/empty" >&2; exit 1; }
test -s "build/Payload/Subway Tools.app/DiagramSans-Bold.otf" || { echo "ERROR: DiagramSans-Bold.otf missing/empty" >&2; exit 1; }
test -f "build/Payload/Subway Tools.app/DiagramSans-OFL.txt" || { echo "ERROR: DiagramSans-OFL.txt missing" >&2; exit 1; }
echo "diagram fonts verified in app bundle"
for _pm in "build/Payload/Subway Tools.app/PrivacyInfo.xcprivacy" "$APPEX_DIR/PrivacyInfo.xcprivacy" "$INTENTS_APPEX_DIR/PrivacyInfo.xcprivacy" "$WATCH_DIR/PrivacyInfo.xcprivacy"; do
  test -f "$_pm" || { echo "ERROR: PrivacyInfo.xcprivacy missing at $_pm" >&2; exit 1; }
  plutil -lint "$_pm"
done
echo "PrivacyInfo.xcprivacy verified in app, both appex and Watch bundles"
# Per-app language (iOS Settings > Subway tools > Language): the .lproj
# folders make iOS offer the language choice; CFBundleLocalizations lists them.
for _l in en zh-Hans zh-Hant es-MX ja de pt-BR; do cp -r "app/${_l}.lproj" "build/Payload/Subway Tools.app/"; done
xcrun ibtool --compile "build/Payload/Subway Tools.app/LaunchScreen26C82.storyboardc" --sdk iphoneos app/LaunchScreen26C82.storyboard
cp web/offline/index.html "build/Payload/Subway Tools.app/web/index.html"
# C81: inline base64 images externalised by build_offline.py to
# web/offline/img/<sha256-16>.<ext>; index.html references them
# as img/... (bundle web/img/). Copy the whole set and verify
# every reference resolves and no unreferenced file rides along.
mkdir -p "build/Payload/Subway Tools.app/web/img"
cp web/offline/img/* "build/Payload/Subway Tools.app/web/img/"
python3 - <<'PYEOF'
import pathlib, re, sys
app = pathlib.Path("build/Payload/Subway Tools.app/web")
html = (app / "index.html").read_text(encoding="utf-8")
refs = set(re.findall(r"img/[0-9a-f]{16}\.(?:png|jpg|gif|webp|svg)", html))
files = {"img/" + f.name for f in (app / "img").iterdir() if f.is_file()}
empty = [r for r in refs if (app / r).stat().st_size == 0] if refs <= files else []
if not refs or refs != files or empty:
    print("ERROR: web/img mismatch refs=%d files=%d missing=%s extra=%s empty=%s"
          % (len(refs), len(files), sorted(refs - files)[:5],
             sorted(files - refs)[:5], empty[:5]), file=sys.stderr)
    sys.exit(1)
print("web/img verified:", len(files), "files,",
      sum((app / r).stat().st_size for r in refs), "bytes")
PYEOF
cp web/offline/vue.global.prod.js web/offline/hammer.min.js web/offline/svg-pan-zoom.js "build/Payload/Subway Tools.app/web/"
# Full MIT/BSD licence texts for the three bundled JS libs
# (2026-12-13, 26A71 report: only Hammer's banner shipped
# before; Vue/svg-pan-zoom had no licence text in the bundle).
cp web/offline/THIRD-PARTY-LICENSES.txt "build/Payload/Subway Tools.app/web/THIRD-PARTY-LICENSES.txt"
test -s "build/Payload/Subway Tools.app/web/THIRD-PARTY-LICENSES.txt" || { echo "ERROR: web/THIRD-PARTY-LICENSES.txt missing/empty" >&2; exit 1; }
cp web/offline/MTR2.9.0.pdf "build/Payload/Subway Tools.app/web/MTR2.9.0.pdf"
# Open-source component library only (user 2026-12-07): the
# Central Go designer package was removed for copyright reasons;
# web/mainsign/ now contains only cgoui/ (@centralgo/cgo-ui,
# Apache-2.0, LICENSE + modification notice retained), explained
# on the 组件库 page in Settings > General.
mkdir -p "build/Payload/Subway Tools.app/web/mainsign" && cp -R web/mainsign/cgoui "build/Payload/Subway Tools.app/web/mainsign/cgoui"
test -f "build/Payload/Subway Tools.app/web/mainsign/cgoui/cgo-ui.classic.js" || { echo "ERROR: web/mainsign/cgoui/cgo-ui.classic.js missing" >&2; exit 1; }
test -f "build/Payload/Subway Tools.app/web/mainsign/cgoui/LICENSE" || { echo "ERROR: web/mainsign/cgoui/LICENSE missing" >&2; exit 1; }
test -f "build/Payload/Subway Tools.app/web/mainsign/cgoui/index.html" || { echo "ERROR: web/mainsign/cgoui/index.html missing" >&2; exit 1; }
test -f "build/Payload/Subway Tools.app/web/mainsign/cgoui/cgo_clr.css" || { echo "ERROR: web/mainsign/cgoui/cgo_clr.css missing" >&2; exit 1; }
test -f "build/Payload/Subway Tools.app/web/mainsign/cgoui/cgo_element.css" || { echo "ERROR: web/mainsign/cgoui/cgo_element.css missing" >&2; exit 1; }
# App icons only: the 13 airline icons (air-*.png in app/icons.json)
# are third-party artwork and must not enter the bundle, so decode
# icons.json here with those entries filtered out.
python3 -c "import base64,json,pathlib; app=pathlib.Path('build/Payload/Subway Tools.app'); [ (app/name).write_bytes(base64.b64decode(b64)) for name,b64 in json.loads(pathlib.Path('app/icons.json').read_text()).items() if not name.startswith('air-') ]"
# Hard guard: no airline artwork may enter the bundle. (The
# 中国铁路 button icon is user-supplied artwork, 2026-12-17,
# decoded below as ChinaRailIcon.png — allowed by user request.)
python3 -c "import pathlib,sys; app=pathlib.Path('build/Payload/Subway Tools.app'); bad=[p.name for p in app.glob('air-*.png')]; print('ERROR: third-party airline icons in bundle: '+', '.join(bad), file=sys.stderr) or sys.exit(1) if bad else None"
# C81: the Beijing Splash.jpg/SplashDark.jpg loose copies are no
# longer decoded into the bundle — refreshSplashImage never picks
# them (universal/iPad/Duo pairs below are the live set) and
# the web BJ fallback now loads web/img. app/splash*.b64 sources
# stay in the repo.
# 26H06: Liquid Glass settings preview photo (user's train photo).
python3 -c "import base64; open('build/Payload/Subway Tools.app/GlassPreview.jpg','wb').write(base64.b64decode(open('app/glass-preview.b64').read()))"
# Welcome-page hero (user 2026-12-17): user's Beijing track-layout
# diagram pair, light on white / dark on black, picked by appearance
# in WhatsNewHeroImageView (AppDelegate.swift).
python3 -c "import base64; open('build/Payload/Subway Tools.app/WelcomeDiagram.jpg','wb').write(base64.b64decode(open('app/welcome-diagram.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/WelcomeDiagramDark.jpg','wb').write(base64.b64decode(open('app/welcome-diagram-dark.b64').read()))"
test -s "build/Payload/Subway Tools.app/WelcomeDiagram.jpg" || { echo "ERROR: WelcomeDiagram.jpg missing/empty" >&2; exit 1; }
test -s "build/Payload/Subway Tools.app/WelcomeDiagramDark.jpg" || { echo "ERROR: WelcomeDiagramDark.jpg missing/empty" >&2; exit 1; }
# Appearance picker previews reuse the SplashST/SplashSTDark posters
# below (BUG04 dedup: AppearanceLight/AppearanceDark were byte-identical
# copies; AppearanceView now loads the SplashST pair directly).
# 26H08: Liquid Glass slider end glyphs (user-supplied outline/solid
# overlapping-shapes artwork, cut to alpha template images; @3x so
# UIImage(named:) reports ~20pt).
python3 -c "import base64; open('build/Payload/Subway Tools.app/GlassSliderMin@3x.png','wb').write(base64.b64decode(open('app/glass-slider-min.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/GlassSliderMax@3x.png','wb').write(base64.b64decode(open('app/glass-slider-max.b64').read()))"
# 26A01: smart-display card icon (user-supplied interlaced-star artwork,
# cut to an alpha template image; @3x so UIImage(named:) reports ~31pt,
# SwiftUI frames it at 17pt and tints via .primary for light/dark).
python3 -c "import base64; open('build/Payload/Subway Tools.app/SmartIcon@3x.png','wb').write(base64.b64decode(open('app/smart-icon.b64').read()))"
# 26C29: Beijing train front illustration icons (user-supplied
# cut-outs, order DKZ4(G)/SFM01(B)/SFM02(B)/SFM04(B)+SFM04A(B)/
# SFM07(B)/BDK06/BDK06), decoded from .b64 like other artwork.
for pair in dkz4g:TrainIconDKZ4G sfm01b:TrainIconSFM01B sfm02b:TrainIconSFM02B sfm04b:TrainIconSFM04B sfm07b:TrainIconSFM07B bdk06a:TrainIconBDK06A bdk06b:TrainIconBDK06B bjd02:TrainIconBJD02 dkz16b:TrainIconDKZ16B sfm86:TrainIconSFM86 zbm06:TrainIconZBM06 sfm05:TrainIconSFM05 dkz13b:TrainIconDKZ13B dkz47b:TrainIconDKZ47B dkz106:TrainIconDKZ106 zbm13:TrainIconZBM13 bdk09:TrainIconBDK09 ccd5116:TrainIconCCD5116 c29-capital-airport_01_6B5B82E3:TrainIconC29_capital-airport_01_6B5B82E3 c29-capital-airport_02_220A40C2:TrainIconC29_capital-airport_02_220A40C2 c29-capital-apm_01_DE575CF8:TrainIconC29_capital-apm_01_DE575CF8 c29-capital-apm_02_4D0BBFDE:TrainIconC29_capital-apm_02_4D0BBFDE c29-changping_01_0603F508:TrainIconC29_changping_01_0603F508 c29-changping_02_6246800F:TrainIconC29_changping_02_6246800F c29-changping_03_B12B2774:TrainIconC29_changping_03_B12B2774 c29-changping_04_EBC9474D:TrainIconC29_changping_04_EBC9474D c29-changping_05_761A84E9:TrainIconC29_changping_05_761A84E9 c29-daxing-airport_01_9CE18DE1:TrainIconC29_daxing-airport_01_9CE18DE1 c29-daxing-airport_02_9E4E899D:TrainIconC29_daxing-airport_02_9E4E899D c29-daxing-airport_03_3616CFF1:TrainIconC29_daxing-airport_03_3616CFF1 c29-daxing-airport_04_EFCBB495:TrainIconC29_daxing-airport_04_EFCBB495 c29-fangshan_01_A0098C8B:TrainIconC29_fangshan_01_A0098C8B c29-fangshan_02_BB42B31A:TrainIconC29_fangshan_02_BB42B31A c29-jingxiong_01_00E29955:TrainIconC29_jingxiong_01_00E29955 c29-jingxiong_02_646FB51F:TrainIconC29_jingxiong_02_646FB51F c29-jingxiong_03_B592CEB7:TrainIconC29_jingxiong_03_B592CEB7 c29-line04_01_5D32C9C6:TrainIconC29_line04_01_5D32C9C6 c29-line07_01_7E6344B0:TrainIconC29_line07_01_7E6344B0 c29-line08_01_6371A3BB:TrainIconC29_line08_01_6371A3BB c29-line08_02_7554D22B:TrainIconC29_line08_02_7554D22B c29-line09_01_6E27C7D9:TrainIconC29_line09_01_6E27C7D9 c29-line09_02_1BE139B1:TrainIconC29_line09_02_1BE139B1 c29-line10_01_187A89E6:TrainIconC29_line10_01_187A89E6 c29-line10_02_1BBE81EB:TrainIconC29_line10_02_1BBE81EB c29-line10_03_EC67D782:TrainIconC29_line10_03_EC67D782 c29-line11_01_0523B12F:TrainIconC29_line11_01_0523B12F c29-line12_01_F375666A:TrainIconC29_line12_01_F375666A c29-line12_02_8820BA39:TrainIconC29_line12_02_8820BA39 c29-line13-placeholder_01_C7983B27:TrainIconC29_line13-placeholder_01_C7983B27 c29-line13_01_B7718E5A:TrainIconC29_line13_01_B7718E5A c29-line13_02_0592A473:TrainIconC29_line13_02_0592A473 c29-line13_03_51C2CD99:TrainIconC29_line13_03_51C2CD99 c29-line13_04_D3DC53E6:TrainIconC29_line13_04_D3DC53E6 c29-line14_01_42B26DDD:TrainIconC29_line14_01_42B26DDD c29-line14_02_62BBA0BE:TrainIconC29_line14_02_62BBA0BE c29-line15_01_775CB014:TrainIconC29_line15_01_775CB014 c29-line15_02_7DBA3EF7:TrainIconC29_line15_02_7DBA3EF7 c29-line15_03_57DB9838:TrainIconC29_line15_03_57DB9838 c29-line16_01_F0A23FF5:TrainIconC29_line16_01_F0A23FF5 c29-line16_02_6C28FE09:TrainIconC29_line16_02_6C28FE09 c29-line17_01_E8AD528B:TrainIconC29_line17_01_E8AD528B c29-line17_02_BC88046E:TrainIconC29_line17_02_BC88046E c29-line19_01_6EC6CE9F:TrainIconC29_line19_01_6EC6CE9F c29-line19_02_22C3970B:TrainIconC29_line19_02_22C3970B c29-line22_01_F54DD5F8:TrainIconC29_line22_01_F54DD5F8 c29-line22_02_166A171F:TrainIconC29_line22_02_166A171F c29-qianmen-tram_01_5861171F:TrainIconC29_qianmen-tram_01_5861171F c29-s1_01_D4C4261A:TrainIconC29_s1_01_D4C4261A c29-weigong-fanghuali_01_48F92E66:TrainIconC29_weigong-fanghuali_01_48F92E66 c29-xijiao_01_1912BD4F:TrainIconC29_xijiao_01_1912BD4F c29-yanfang_01_BBD4B119:TrainIconC29_yanfang_01_BBD4B119 c29-yanfang_02_15E7EF4A:TrainIconC29_yanfang_02_15E7EF4A c29-yizhuang-t1_01_BFCC005F:TrainIconC29_yizhuang-t1_01_BFCC005F c29-yizhuang_01_C7739E7B:TrainIconC29_yizhuang_01_C7739E7B c29-yizhuang_02_780CC664:TrainIconC29_yizhuang_02_780CC664 sy-dkz18:TrainIconSY_DKZ18 sy-sy1:TrainIconSY_SY1 sy-sy1dy:TrainIconSY_SY1DY sy-sfm09:TrainIconSY_SFM09 sy-sym02:TrainIconSY_SYM02 sy-sym03:TrainIconSY_SYM03 sy-sym04:TrainIconSY_SYM04 sy-sym06:TrainIconSY_SYM06 sy-sym09:TrainIconSY_SYM09 sy-sym09-add:TrainIconSY_SYM09ADD sy-sym10:TrainIconSY_SYM10 sy-hunnan-qkz1:TrainIconSY_HNQKZ1 sy-hunnan-qkz2:TrainIconSY_HNQKZ2 sy-hunnan-qkz3:TrainIconSY_HNQKZ3 sjz-line1a:TrainIconSJZ_Line1A sjz-line1b:TrainIconSJZ_Line1B sjz-line2:TrainIconSJZ_Line2 sjz-line3:TrainIconSJZ_Line3 sjz-line4:TrainIconSJZ_Line4 placeholder:TrainIconPlaceholder; do
  python3 -c "import base64,sys; open('build/Payload/Subway Tools.app/'+sys.argv[2]+'.png','wb').write(base64.b64decode(open('app/train-icon-'+sys.argv[1]+'.b64').read()))" "${pair%%:*}" "${pair##*:}"
  test -s "build/Payload/Subway Tools.app/${pair##*:}.png" || { echo "ERROR: ${pair##*:}.png missing/empty" >&2; exit 1; }
done
# 26C30: BDK07 replacement front + small train spec icon (template).
python3 -c "import base64; open('build/Payload/Subway Tools.app/TrainIconLine19New.png','wb').write(base64.b64decode(open('app/train-icon-line19-new.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/TrainIconC30_bdk07.png','wb').write(base64.b64decode(open('app/train-icon-c30-bdk07.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/TrainSpecIcon.png','wb').write(base64.b64decode(open('app/train-spec-icon.b64').read()))"
test -s "build/Payload/Subway Tools.app/TrainIconC30_bdk07.png" || { echo "ERROR: TrainIconC30_bdk07.png missing/empty" >&2; exit 1; }
test -s "build/Payload/Subway Tools.app/TrainSpecIcon.png" || { echo "ERROR: TrainSpecIcon.png missing/empty" >&2; exit 1; }
# Universal launch splash (26D100): ONE pair for the whole app —
# user-supplied 'Subway Tools' posters, picked by dark/light only.
# C81: the unreferenced per-city posters (SY..WX) no longer ride
# in the bundle, native or web-inline; sources stay in the repo.
# iPad launch posters (26A78, user-supplied landscape pair; light
# edited 城轨通->轻地铁 + nose logo->A): native/web splash on iPad
# LANDSCAPE only, aspect-fill; iPad portrait uses the SplashST
# (iPhone) pair above enlarged aspect-fill (2026-12-16).
# iPad portrait launch posters (2026-12-18, user pair 1206x1609):
# iPad portrait only, picked in refreshSplashImage; iPad landscape
# keeps the SplashIPad pair above.
# iPhone Duo inner-screen portrait posters (2026-12-18, user pair
# 1206x1714): unfolded Duo portrait only; inner landscape keeps
# the SplashIPad pair, folded outer keeps SplashDuoOuter below.
# iPhone Duo outer-screen launch posters (2026-12-17, user pair,
# 1206x1755): folded Duo only, picked in refreshSplashImage by
# window size (short side 445-600pt, squarish aspect — regular
# iPhones stay <=440pt short side, unfolded Duo inner is 600pt+).
# Unfolded Duo (inner screen) reuses the SplashIPad pair above
# (user 2026-12-17: 内屏同iPad), no extra files.
# Beijing Temple-of-Heaven pink mark (Dec-26 window only,
# Dec26PinkTheme); the old pink splash pair was deleted
# 2026-12-27, blue poster pairs below are the only splash set.
python3 -c "import base64; open('build/Payload/Subway Tools.app/BeijingLogoDec26Pink.png','wb').write(base64.b64decode(open('app/beijing-logo-dec26-pink.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SplashST.jpg','wb').write(base64.b64decode(open('app/splash-st.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SplashSTDark.jpg','wb').write(base64.b64decode(open('app/splash-st-dark.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SplashIPad.jpg','wb').write(base64.b64decode(open('app/splash-ipad.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SplashIPadDark.jpg','wb').write(base64.b64decode(open('app/splash-ipad-dark.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SplashIPadPortrait.jpg','wb').write(base64.b64decode(open('app/splash-ipad-portrait.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SplashIPadPortraitDark.jpg','wb').write(base64.b64decode(open('app/splash-ipad-portrait-dark.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SplashDuoInnerPortrait.jpg','wb').write(base64.b64decode(open('app/splash-duo-inner-portrait.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SplashDuoInnerPortraitDark.jpg','wb').write(base64.b64decode(open('app/splash-duo-inner-portrait-dark.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SplashDuoOuter.jpg','wb').write(base64.b64decode(open('app/splash-duo-outer.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SplashDuoOuterDark.jpg','wb').write(base64.b64decode(open('app/splash-duo-outer-dark.b64').read()))"
# BUG04 dedup: the former SplashST.png/SplashSTDark.png copies held the
# same JPEG bytes under .png names and are gone. UIImage(named:) missed
# the .jpg pair on device (26D104), but both loaders (AppDelegate splash,
# AppearanceView preview) fall back to an explicit .jpg bundle path, so
# the single .jpg pair is sufficient and suffix matches format.
# C81 guard: no unreferenced per-city splash (or the deleted
# pink pair) may re-enter the bundle; the live
# universal/iPad/Duo blue pairs must be present.
python3 - <<'PYEOF'
import pathlib, sys
app = pathlib.Path("build/Payload/Subway Tools.app")
dead = ["Splash.jpg", "SplashDark.jpg",
        "SplashDec26Pink.jpg", "SplashDec26PinkDark.jpg"] + [
    "Splash%s%s.jpg" % (c, d)
    for c in ("SY", "SH", "HB", "DL", "JH", "CZ", "CQ", "CC",
              "SZ", "CD", "QD", "SJZ", "TJ", "WX")
    for d in ("", "Dark")]
# Blue pairs must all ship; per-city posters stay dead.
live = ["SplashST.jpg", "SplashSTDark.jpg", "SplashIPad.jpg",
        "SplashIPadDark.jpg", "SplashIPadPortrait.jpg",
        "SplashIPadPortraitDark.jpg",
        "SplashDuoInnerPortrait.jpg",
        "SplashDuoInnerPortraitDark.jpg",
        "SplashDuoOuter.jpg", "SplashDuoOuterDark.jpg"]
bad = [n for n in dead if (app / n).exists()]
missing = [n for n in live if not (app / n).exists()]
if bad or missing:
    print("ERROR: splash set wrong, dead present=%s live missing=%s"
          % (bad, missing), file=sys.stderr)
    sys.exit(1)
print("splash set verified: blue pairs only, pink pair deleted")
PYEOF
echo "== 3b. Siri data resources (26E113: same sources as the web pages) =="
# The query intents in AppIntents.swift answer from the app's own
# data. Bundle the SAME files the web pages inline — web/timetable/
# *.json (first/last trains; qd.json/sjz.json included since 26E113)
# and web/latlng/latlng-*.json (station coordinates) — copied
# verbatim, plus ONE derived index (city display names, line display
# names, station name lists) generated here from the same
# routes.json / stations.json sources. No hand-copied second dataset.
APP_ROOT="build/Payload/Subway Tools.app"
mkdir -p "$APP_ROOT/timetable" "$APP_ROOT/latlng"
for f in web/timetable/*.json; do cp "$f" "$APP_ROOT/timetable/"; done
rm -f "$APP_ROOT"/timetable/kh.json "$APP_ROOT"/timetable/tp.json "$APP_ROOT"/timetable/tyu.json "$APP_ROOT"/timetable/tc.json
# Beijing full-day timetable rides the same glob (bj-full.json,
# generated by web/convert_bj_full.py); since 26C74 the widget
# reads it from the App Group copy the app syncs on launch
# (WidgetTimetableSync), so it still answers from real
# departures without bundling a second copy in the appex.
test -f "$APP_ROOT/timetable/bj-full.json" || { echo "ERROR: timetable/bj-full.json missing - Beijing next-train would fall back to estimates" >&2; exit 1; }
# C81 timetable SQLite shadow: audit found a full JSON->SQLite
# migration has no IPA gain (JSON already minified, zip closes
# the gap), so the database is built ONLY as a build-time
# equivalence check and never enters the bundle. Every bundled
# timetable JSON is stored byte-for-byte, read back, hash- and
# JSON-validated, and integrity-checked; sizes are printed so
# the no-gain call stays measured, not assumed.
python3 - <<'PYEOF'
import hashlib, json, pathlib, sqlite3, sys
src = pathlib.Path("build/Payload/Subway Tools.app/timetable")
files = sorted(f for f in src.glob("*.json")
               if not f.name.endswith(".draft.json"))
assert files, "no timetable JSON to shadow"
db_path = pathlib.Path("build/timetable-shadow.sqlite")
db_path.unlink(missing_ok=True)
db = sqlite3.connect(db_path)
db.execute("CREATE TABLE timetable_file ("
           "name TEXT PRIMARY KEY, sha256 TEXT NOT NULL, "
           "bytes INTEGER NOT NULL, payload BLOB NOT NULL)")
total = 0
for f in files:
    raw = f.read_bytes()
    total += len(raw)
    db.execute("INSERT INTO timetable_file VALUES (?, ?, ?, ?)",
               (f.name, hashlib.sha256(raw).hexdigest(), len(raw), raw))
db.commit()
assert db.execute("PRAGMA integrity_check").fetchone()[0] == "ok"
rows = db.execute("SELECT name, sha256, bytes, payload "
                  "FROM timetable_file ORDER BY name").fetchall()
assert len(rows) == len(files), "shadow row count mismatch"
for name, sha, size, payload in rows:
    raw = (src / name).read_bytes()
    assert payload == raw and size == len(raw), name
    assert hashlib.sha256(payload).hexdigest() == sha, name
    json.loads(payload.decode("utf-8"))
db.close()
print("timetable SQLite shadow verified:", len(files), "files,",
      "JSON", total, "bytes, shadow DB", db_path.stat().st_size,
      "bytes (build-time only, not bundled)")
PYEOF
test ! -e "$APP_ROOT/timetable-shadow.sqlite" || { echo "ERROR: timetable shadow DB must not enter the bundle" >&2; exit 1; }
# Station exits/facilities for the 车站地图 card (RealMapView
# reads station-info/<city>.json; Beijing only for now).
mkdir -p "$APP_ROOT/station-info"
for f in web/station-info/*.json; do cp "$f" "$APP_ROOT/station-info/"; done
mkdir -p "$APP_ROOT/station-exits"
for f in web/station-exits/*.json; do cp "$f" "$APP_ROOT/station-exits/"; done
test -f "$APP_ROOT/station-exits/bj.json" || { echo "ERROR: station-exits/bj.json missing - 出入口口钉 would not draw" >&2; exit 1; }
test -f "$APP_ROOT/station-info/bj.json" || { echo "ERROR: station-info/bj.json missing - map card would show 暂无数据" >&2; exit 1; }
# Real track geometry for the real map (all cities, user
# 2026-12-13 「全部更换」; web/gen_track_geo.py +
# web/gen_track_all.py from OpenStreetMap route relations,
# ODbL — attribution in privacy policy + third-party list,
# not on the map). Rides in the bundle like station-info;
# segments missing from a city's file keep Catmull-Rom.
mkdir -p "$APP_ROOT/track"
for f in web/track/*.json; do cp "$f" "$APP_ROOT/track/"; done
test -f "$APP_ROOT/track/track-bj.json" || { echo "ERROR: track/track-bj.json missing - Beijing real map would fall back to smoothing" >&2; exit 1; }
test -f "$APP_ROOT/track/track-sh.json" || { echo "ERROR: track/track-sh.json missing - Shanghai real map would fall back to smoothing" >&2; exit 1; }
# Construction-line station coordinates for the 48城建设地图
# (2026-12-20; web/gen_construction_coords.py packs the
# harvested WGS-84 coordinates per city — OSM/Wikidata/
# existing latlng, null where no real source, Beijing
# 22号线/京雄快线/大兴机场线北延 deliberately unpacked).
# RealMapView loads construction-coords/construction-<city>.json
# per city while the 建设地图 overlay is on and draws only
# segments whose adjacent stations both carry coordinates.
mkdir -p "$APP_ROOT/construction-coords"
for f in web/construction-coords/*.json; do cp "$f" "$APP_ROOT/construction-coords/"; done
test -f "$APP_ROOT/construction-coords/construction-bj.json" || { echo "ERROR: construction-coords/construction-bj.json missing - 建设地图 would draw no construction lines" >&2; exit 1; }
test -f "$APP_ROOT/construction-coords/construction-sy.json" || { echo "ERROR: construction-coords/construction-sy.json missing - 建设地图 would draw no construction lines" >&2; exit 1; }
# C44 station structure geometry (Beijing OSM platform faces/edges)
mkdir -p "$APP_ROOT/structure-geo"
for f in web/structure-geo/*.json; do cp "$f" "$APP_ROOT/structure-geo/"; done
test -f "$APP_ROOT/structure-geo/structure-bj.json" || { echo "ERROR: structure-geo/structure-bj.json missing - 北京车站结构 would fall back to schematic boxes" >&2; exit 1; }
# 配线图 Beijing only (2026-12-21 user): Beijing keeps its
# original SierraQin diagram in the web map; the other 47
# cities self-drawn diagrams are cancelled and must not
# be bundled.
test ! -d "$APP_ROOT/track-diagram" || { echo "ERROR: non-Beijing track diagrams must not ship" >&2; exit 1; }
# Featured stations (user 2026-12-06 「都加」): station-page
# 「特色站」 label + description and line-map star marks.
# Native reads featured/<city>.json; the web build inlines
# the same file as FEATURED_SEED (build_offline.py T4).
mkdir -p "$APP_ROOT/featured"
for f in web/featured/*.json; do cp "$f" "$APP_ROOT/featured/"; done
test -f "$APP_ROOT/featured/bj.json" || { echo "ERROR: featured/bj.json missing - featured-station marks would be absent" >&2; exit 1; }
# Beijing official inter-station distances (bjmoa.cn, harvested
# 2026-12-02; TransferData loads distances/bj.json for segKm).
mkdir -p "$APP_ROOT/distances"
for f in web/distances/*.json; do cp "$f" "$APP_ROOT/distances/"; done
test -f "$APP_ROOT/distances/bj.json" || { echo "ERROR: distances/bj.json missing - Beijing fares would fall back to pixel estimates" >&2; exit 1; }
for f in web/latlng/*.json; do cp "$f" "$APP_ROOT/latlng/"; done
rm -f "$APP_ROOT"/latlng/latlng-kh.json "$APP_ROOT"/latlng/latlng-tp.json "$APP_ROOT"/latlng/latlng-tyu.json "$APP_ROOT"/latlng/latlng-tc.json
# Per-city line-map download sizes for the native Switch City page
# (generated by web/gen_map_sizes.py in step 1 from the map files).
# Station elevation types （地上站/高架站， OSM-derived,
# web/gen_station_elevation.py): native station detail / map
# cards / map pins read station-elevation.json at the bundle
# root; the web page inlines the same file (build_offline.py).
cp web/station-elevation.json "$APP_ROOT/"
test -f "$APP_ROOT/station-elevation.json" || { echo "ERROR: station-elevation.json missing - elevation tags would be absent" >&2; exit 1; }
cp web/map-sizes.json "$APP_ROOT/"
test -f "$APP_ROOT/map-sizes.json" || { echo "ERROR: map-sizes.json missing - Switch City would show no download sizes" >&2; exit 1; }
python3 - <<'PYEOF'
import json, os
CITIES = [
    ("bj", "北京", "web"), ("sy", "沈阳", "web/shenyang"),
    ("sh", "上海", "web/shanghai"), ("hb", "哈尔滨", "web/harbin"),
    ("dl", "大连", "web/dalian"), ("jh", "金华", "web/jinhua"),
    ("cz", "常州", "web/changzhou"), ("cq", "重庆", "web/chongqing"),
    ("cc", "长春", "web/changchun"), ("sz", "深圳", "web/shenzhen"),
    ("cd", "成都", "web/chengdu"), ("qd", "青岛", "web/qingdao"),
    ("sjz", "石家庄", "web/shijiazhuang"),
    ("gz", "广州", "web/guangzhou"), ("nj", "南京", "web/nanjing"),
    ("wh", "武汉", "web/wuhan"), ("hz", "杭州", "web/hangzhou"),
    ("zz", "郑州", "web/zhengzhou"), ("xa", "西安", "web/xian"),
    ("su", "苏州", "web/suzhou"), ("hf", "合肥", "web/hefei"),
    ("jn", "济南", "web/jinan"), ("cs", "长沙", "web/changsha"),
    ("fz", "福州", "web/fuzhou"), ("km", "昆明", "web/kunming"),
    ("nc", "南昌", "web/nanchang"), ("ly", "洛阳", "web/luoyang"),
    ("dg", "东莞", "web/dongguan"), ("ty", "太原", "web/taiyuan"),
    ("nt", "南通", "web/nantong"), ("lz", "兰州", "web/lanzhou"),
    ("hhht", "呼和浩特", "web/hohhot"), ("tz", "台州", "web/taizhou"), ("hk", "香港", "web/hongkong"), ("xz", "徐州", "web/xuzhou"), ("xm", "厦门", "web/xiamen"), ("wuhu", "芜湖", "web/wuhu"), ("wz", "温州", "web/wenzhou"), ("wlmq", "乌鲁木齐", "web/urumqi"), ("sx", "绍兴", "web/shaoxing"), ("nb", "宁波", "web/ningbo"), ("nn", "南宁", "web/nanning"), ("gy", "贵阳", "web/guiyang"), ("fs", "佛山", "web/foshan"), ("chuzhou", "滁州", "web/chuzhou"), ("mo", "澳门", "web/macau"),
    ("tj", "天津", "web/tianjin"), ("wx", "无锡", "web/wuxi"),
    ("ly", "洛阳", "web/luoyang"), ("gz", "广州", "web/guangzhou"),
    ("nj", "南京", "web/nanjing"),
    ("wh", "武汉", "web/wuhan"), ("hz", "杭州", "web/hangzhou"),
    ("zz", "郑州", "web/zhengzhou"),
    ("xa", "西安", "web/xian"), ("su", "苏州", "web/suzhou"),
    ("hf", "合肥", "web/hefei"), ("jn", "济南", "web/jinan"),
    ("cs", "长沙", "web/changsha"), ("fz", "福州", "web/fuzhou"),
    ("km", "昆明", "web/kunming"), ("nc", "南昌", "web/nanchang"),
]
def load(p):
    with open(p, encoding="utf-8") as f:
        return json.load(f)
index = {}
for key, name, folder in CITIES:
    routes = load(os.path.join(folder, "routes.json"))
    stations = load(os.path.join(folder, "stations.json"))
    lines = {k: (v.get("name") or k) for k, v in (routes.get("lines") or {}).items()}
    colors = {k: (v.get("color") or "") for k, v in (routes.get("lines") or {}).items()}
    # Per-line station sequences in line order (routes.json):
    # the static widget's 上一站/下一站 buttons step along the
    # current line's order (WidgetData.lineStationSequence).
    line_stations = {k: (v.get("stations") or []) for k, v in (routes.get("lines") or {}).items()}
    index[key] = {"name": name, "lines": lines, "colors": colors, "stations": [s["n"] for s in stations], "lineStations": line_stations}
# 26D18 Watch refresh (user 2027-01-01 「Apple Watch的
# 新的东西还是没有更新」): Beijing 22号线 lives only in
# the timetable tables (bj.json/bj-full.json) and the
# main app's plan overlay — web/routes.json+stations.json
# have no 22, so this index (Watch station list/search +
# widget station pick) could not reach any 22 station
# even though its timetable data shipped. Merge the
# opened 红庙—平谷 sequence (PlanData.line22 order) into
# the Beijing index entry: line name/colour, station
# order for prev/next stepping, and the station names
# the Watch list searches. Construction-only west
# stations （东大桥/金台夕照 on 22) stay out.
_bj = index["bj"]
_line22 = ["红庙", "慈云寺", "甘露园", "定福庄", "管庄",
           "永顺", "运河商务区", "芙蓉西路", "北运河东",
           "潞源", "潞源东", "燕郊", "神威大街", "潮白大街",
           "高楼", "齐心庄", "马坊物流港", "马昌营",
           "国农港", "平谷"]
_bj["lines"]["22"] = "22号线"
_bj["colors"]["22"] = "#F4C1CA"
_bj["lineStations"]["22"] = _line22
for _s in _line22:
    if _s not in _bj["stations"]:
        _bj["stations"].append(_s)
print("index: Beijing 22号线 merged, bj stations:",
      len(_bj["stations"]))
out = "build/Payload/Subway Tools.app/timetable/index.json"
with open(out, "w", encoding="utf-8") as f:
    json.dump(index, f, ensure_ascii=False)
print("wrote", out, "cities:", len(index))
PYEOF
ls "$APP_ROOT/timetable" | head -20
# First/last-train widget timetable dedup (26C74): the appex
# bundles ONLY timetable/index.json (city/line names, station
# lists, sequences — the fallback that lets the widget render
# its station pick before the app's first launch). The per-city
# tables + bj-full + sh-headway are NOT copied anymore: the
# main app syncs its bundled timetable/*.json into the App
# Group container on every launch (WidgetTimetableSync) and
# WidgetData.timetableURL reads there first, degrading to
# index + empty data (placeholder, no crash) until the first
# sync or if a re-signing tool strips the group. The Watch
# companion below keeps its own full copy (its group container
# is watch-local and never synced).
mkdir -p "$APPEX_DIR/timetable"
cp "$APP_ROOT/timetable/index.json" "$APPEX_DIR/timetable/"
test -f "$APPEX_DIR/timetable/index.json" || { echo "ERROR: appex timetable/index.json missing - widget would have no fallback data" >&2; exit 1; }
test ! -f "$APPEX_DIR/timetable/bj.json" || { echo "ERROR: appex timetable/bj.json present - 26C74 dedup regressed (widget must read the App Group copy)" >&2; exit 1; }
test ! -f "$APPEX_DIR/timetable/bj-full.json" || { echo "ERROR: appex timetable/bj-full.json present - 26C74 dedup regressed (widget must read the App Group copy)" >&2; exit 1; }
[ "$(ls "$APPEX_DIR/timetable" | wc -l)" -eq 1 ] || { echo "ERROR: appex timetable/ must contain index.json only (26C74 dedup)" >&2; ls "$APPEX_DIR/timetable" >&2; exit 1; }
echo "widget timetable dedup verified (appex carries index.json only):"
ls "$APPEX_DIR/timetable"
# The INExtension options handler (WidgetIntents.appex, step 2d)
# reads only the index (city names + station names) for the
# widget edit panel's option lists — copy just that one file.
mkdir -p "$INTENTS_APPEX_DIR/timetable"
cp "$APP_ROOT/timetable/index.json" "$INTENTS_APPEX_DIR/timetable/"
test -f "$INTENTS_APPEX_DIR/timetable/index.json" || { echo "ERROR: WidgetIntents.appex timetable/index.json missing - edit panel would have no options" >&2; exit 1; }
echo "intents appex index copied:"
ls "$INTENTS_APPEX_DIR/timetable"

# Watch companion data (step 2e): unchanged by the 26C74
# widget dedup — the Watch bundle still carries the full
# offline subset (per-city first/last JSON + index + Beijing
# full-day + Shanghai headways under timetable/, station
# coordinates under latlng/ for 附近车站）, because its App
# Group container is watch-local and the iPhone app's sync
# never reaches it. Draft files stay out.
mkdir -p "$WATCH_DIR/timetable" "$WATCH_DIR/latlng"
for f in "$APP_ROOT"/timetable/*.json; do cp "$f" "$WATCH_DIR/timetable/"; done
rm -f "$WATCH_DIR"/timetable/*.draft.json
for f in web/latlng/*.json; do cp "$f" "$WATCH_DIR/latlng/"; done
rm -f "$WATCH_DIR"/latlng/latlng-kh.json "$WATCH_DIR"/latlng/latlng-tp.json "$WATCH_DIR"/latlng/latlng-tyu.json "$WATCH_DIR"/latlng/latlng-tc.json
test -f "$WATCH_DIR/timetable/index.json" || { echo "ERROR: Watch timetable/index.json missing - Watch app would have no data" >&2; exit 1; }
test -f "$WATCH_DIR/timetable/bj-full.json" || { echo "ERROR: Watch timetable/bj-full.json missing - Beijing next-train would fall back to estimates" >&2; exit 1; }
test -f "$WATCH_DIR/latlng/latlng-bj.json" || { echo "ERROR: Watch latlng/latlng-bj.json missing - nearby stations would be empty" >&2; exit 1; }
echo "Watch timetable + latlng data copied:"
ls "$WATCH_DIR/timetable" | wc -l
ls "$WATCH_DIR/latlng" | wc -l
# 26D18 Watch refresh: latlng-bj.json (423 stations) has
# no 22号线 coordinates either, so Watch 附近车站 could
# never surface a 22 station. Patch ONLY the Watch copy
# with PlanData.geoCoords (same pins the main app map
# uses); 管庄/北运河东 keep their bundled coordinates,
# 运河商务区 takes 通州北关's (same station). Main-app
# latlng is untouched.
python3 - <<'PYEOF'
import json, os
p = os.path.join(os.environ.get("WATCH_DIR", ""),
                 "latlng/latlng-bj.json")
if not os.path.exists(p):
    p = ("build/Payload/Subway Tools.app/Watch/"
         "Subway Lite Watch.app/latlng/latlng-bj.json")
d = json.load(open(p, encoding="utf-8"))
coords = {
    "红庙": [39.91420, 116.47184],
    "慈云寺": [39.91426, 116.48381],
    "甘露园": [39.91569, 116.51524],
    "定福庄": [39.91491, 116.55805],
    "永顺": [39.91201, 116.6357],
    "芙蓉西路": [39.91183, 116.67765],
    "潞源": [39.909114, 116.717962],
    "潞源东": [39.909390, 116.727838],
    "燕郊": [39.931977, 116.8098],
    "神威大街": [39.971138, 116.806493],
    "潮白大街": [39.990785, 116.80522],
    "高楼": [40.002105, 116.85675],
    "齐心庄": [39.99319, 116.93807],
    "马坊物流港": [40.0525, 116.9942],
    "马昌营": [40.1417, 117.0168],
    "国农港": [40.149045, 117.063928],
    "平谷": [40.148698, 117.088754],
}
for k, v in coords.items():
    d.setdefault(k, v)
if "运河商务区" not in d and "通州北关" in d:
    d["运河商务区"] = d["通州北关"]
with open(p, "w", encoding="utf-8") as f:
    json.dump(d, f, ensure_ascii=False)
print("Watch latlng-bj patched with 22号线 coords:",
      len(d), "stations")
PYEOF

echo "== 3c. Native Transfer page data (26H08 full Swift port) =="
# The native transfer page's engine (TransferData.swift) loads the
# SAME files the web transfer page inlines: per-city routes.json
# (lines + edges), stations.json (n/py/ini/x/y/en) and
# transfers.json (virtual-transfer pairs; absent in 6 cities — the
# web tolerates {}), plus Beijing's transfer-dist /
# transfer-carriage / transfer-doors / vt-exits tables. Copied
# verbatim under transfer/<city>/; timetable/<city>.json and
# latlng/latlng-<city>.json already ride in from 3b. No
# hand-copied second dataset.
python3 - <<'PYEOF'
import os, shutil, sys
CITIES = [
    ("bj", "web"), ("sy", "web/shenyang"), ("sh", "web/shanghai"),
    ("hb", "web/harbin"), ("dl", "web/dalian"), ("jh", "web/jinhua"),
    ("cz", "web/changzhou"), ("cq", "web/chongqing"), ("cc", "web/changchun"),
    ("sz", "web/shenzhen"), ("cd", "web/chengdu"), ("qd", "web/qingdao"),
    ("sjz", "web/shijiazhuang"), ("tj", "web/tianjin"), ("wx", "web/wuxi"),
    ("ly", "web/luoyang"), ("dg", "web/dongguan"), ("ty", "web/taiyuan"),
    ("nt", "web/nantong"), ("lz", "web/lanzhou"), ("hhht", "web/hohhot"),
    ("tz", "web/taizhou"), ("hk", "web/hongkong"), ("xz", "web/xuzhou"), ("xm", "web/xiamen"), ("wuhu", "web/wuhu"), ("wz", "web/wenzhou"), ("wlmq", "web/urumqi"), ("sx", "web/shaoxing"), ("nb", "web/ningbo"), ("nn", "web/nanning"), ("gy", "web/guiyang"), ("fs", "web/foshan"), ("chuzhou", "web/chuzhou"), ("mo", "web/macau"), ("gz", "web/guangzhou"), ("nj", "web/nanjing"),
    ("wh", "web/wuhan"), ("hz", "web/hangzhou"), ("zz", "web/zhengzhou"),
    ("xa", "web/xian"), ("su", "web/suzhou"), ("hf", "web/hefei"),
    ("jn", "web/jinan"), ("cs", "web/changsha"), ("fz", "web/fuzhou"),
    ("km", "web/kunming"), ("nc", "web/nanchang"),
]
APP = "build/Payload/Subway Tools.app"
missing = []
for key, folder in CITIES:
    dst = os.path.join(APP, "transfer", key)
    os.makedirs(dst, exist_ok=True)
    for f in ("routes.json", "stations.json"):
        src = os.path.join(folder, f)
        if not os.path.exists(src):
            missing.append(src)
        else:
            shutil.copy(src, os.path.join(dst, f))
    src = os.path.join(folder, "transfers.json")
    if os.path.exists(src):
        shutil.copy(src, os.path.join(dst, "transfers.json"))
BJ_EXTRA = [
    ("web/transfer-dist-bj.json", "transfer-dist.json"),
    ("web/transfer-form-bj.json", "transfer-form.json"),
    ("web/transfer-carriage-bj.json", "transfer-carriage.json"),
    ("web/transfer-doors-bj.json", "transfer-doors.json"),
    ("web/vt-exits-bj.json", "vt-exits.json"),
    ("web/restroom-doors-bj.json", "restroom-doors.json"),
    ("web/beijing/stations-plan.json", "stations-plan.json"),
]
for src, name in BJ_EXTRA:
    if not os.path.exists(src):
        missing.append(src)
    else:
        shutil.copy(src, os.path.join(APP, "transfer", "bj", name))
SH_EXTRA = [
    ("web/transfer-dist-sh.json", "transfer-dist.json"),
    ("web/transfer-form-sh.json", "transfer-form.json"),
]
for src, name in SH_EXTRA:
    if not os.path.exists(src):
        missing.append(src)
    else:
        shutil.copy(src, os.path.join(APP, "transfer", "sh", name))
if missing:
    print("ERROR: transfer data missing:", missing, file=sys.stderr)
    sys.exit(1)
print("transfer data copied for", len(CITIES), "cities")
PYEOF
test -f "$APP_ROOT/transfer/bj/routes.json" || { echo "ERROR: transfer/bj/routes.json missing - native transfer page would have no data" >&2; exit 1; }
test ! -f "$APP_ROOT/transfer/bj/transfer-times.json" || { echo "ERROR: transfer/bj/transfer-times.json must not be bundled (removed 2026-12-10)" >&2; exit 1; }
test -f "$APP_ROOT/transfer/sh/stations.json" || { echo "ERROR: transfer/sh/stations.json missing" >&2; exit 1; }
echo "transfer data in app bundle:"
find "$APP_ROOT/transfer" -name "*.json" | wc -l

# City logos decode from the same web/*.b64 sources the web inlines
# (transparent redraws), so native and web never diverge.
python3 -c "import base64; open('build/Payload/Subway Tools.app/BeijingLogo.png','wb').write(base64.b64decode(open('web/beijing-logo.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/XionganLogo.png','wb').write(base64.b64decode(open('web/upcoming-logos/xiongan.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/ShenyangLogo.png','wb').write(base64.b64decode(open('web/shenyang/logo.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/ShanghaiLogo.png','wb').write(base64.b64decode(open('web/shanghai/logo.b64').read()))"
# 26H08: traveler icon before the route-detail destination label
# （前往{站}（高速）/ airport label) — same artwork the web inlines as
# TRAVELER_ICON (dark) / TRAVELER_ICON_INK (light), 18px in web CSS.
python3 -c "import base64; open('build/Payload/Subway Tools.app/TravelerIcon.png','wb').write(base64.b64decode(open('web/traveler-icon.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/TravelerIconInk.png','wb').write(base64.b64decode(open('web/traveler-icon-ink.b64').read()))"
# 26H08: fare-note icon before 预计 ¥X · 票价连续计费 — same artwork
# the web inlines as FARE_ICON (web/wallet-icon.b64), 18px in web CSS.
python3 -c "import base64; open('build/Payload/Subway Tools.app/FareIcon.png','wb').write(base64.b64decode(open('web/wallet-icon.b64').read()))"
# 查看规划路线 button icon in the native route-detail summary
# (user-supplied grey tile artwork, cut out locally; same 18pt
# slot as the 一卡通 transit icon).
python3 -c "import base64; open('build/Payload/Subway Tools.app/ViewRouteIcon.png','wb').write(base64.b64decode(open('web/viewroute-icon.b64').read()))"
# 中国铁路 button icon (user-supplied 2026-12-17, cut out locally
# with transparent corners, 192x192; 18pt slot in both the native
# route-detail button and the web-overlay rail button).
python3 -c "import base64; open('build/Payload/Subway Tools.app/ChinaRailIcon.png','wb').write(base64.b64decode(open('web/chinarail-icon.b64').read()))"
# 26A18: Notes transfer-marker tile icon (user-supplied grey tile
# with white circular arrows, cut out locally; master
# ~/workspace/settings-icons/transfer.png).
python3 -c "import base64; open('build/Payload/Subway Tools.app/TransferIcon.png','wb').write(base64.b64decode(open('web/transfer-icon.b64').read()))"
# 26A21: white circular-arrows glyph extracted from the TransferIcon
# artwork, drawn inside the Notes small grey tile (fare-icon grey).
python3 -c "import base64; open('build/Payload/Subway Tools.app/TransferGlyph.png','wb').write(base64.b64decode(open('web/transfer-glyph.b64').read()))"
# 26H08: per-city transit-app icons for the native transfer page's
# 一卡通 buttons — the same App Store artwork the web inlines as
# transitIcon (web/*-icon.b64), decoded to TransitIcon<CITY>.png.
# Chengdu has no icon file (web shows none either).
python3 -c "import base64; open('build/Payload/Subway Tools.app/TransitIconBJ.png','wb').write(base64.b64decode(open('web/yikatong-icon.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/TransitIconSY.png','wb').write(base64.b64decode(open('web/shengjingtong-icon.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/TransitIconSH.png','wb').write(base64.b64decode(open('web/metrodaduhui-icon.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/TransitIconHB.png','wb').write(base64.b64decode(open('web/harbinchengshitong-icon.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/TransitIconDL.png','wb').write(base64.b64decode(open('web/dalianjiaotong-icon.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/TransitIconJH.png','wb').write(base64.b64decode(open('web/renwoxing-icon.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/TransitIconCZ.png','wb').write(base64.b64decode(open('web/czmetro-icon.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/TransitIconCQ.png','wb').write(base64.b64decode(open('web/yuchangxing-icon.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/TransitIconCC.png','wb').write(base64.b64decode(open('web/ccmetro-icon.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/TransitIconSZ.png','wb').write(base64.b64decode(open('web/szmetro-icon.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/TransitIconQD.png','wb').write(base64.b64decode(open('web/qdmetro-icon.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/TransitIconSJZ.png','wb').write(base64.b64decode(open('web/sjzmetro-icon.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/TransitIconTJ.png','wb').write(base64.b64decode(open('web/tjmetro-icon.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/TransitIconWX.png','wb').write(base64.b64decode(open('web/mashangxing-icon.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/TransitIconFZ.png','wb').write(base64.b64decode(open('web/mashangxing-icon.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/TransitIconLY.png','wb').write(base64.b64decode(open('web/luoyixing-icon.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/TransitIconGZ.png','wb').write(base64.b64decode(open('web/gzmetro-icon.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/TransitIconNJ.png','wb').write(base64.b64decode(open('web/njmetro-icon.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/TransitIconWH.png','wb').write(base64.b64decode(open('web/whmetro-icon.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/TransitIconHZ.png','wb').write(base64.b64decode(open('web/hzmetro-icon.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/TransitIconZZ.png','wb').write(base64.b64decode(open('web/zzmetro-icon.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/TransitIconXA.png','wb').write(base64.b64decode(open('web/xametro-icon.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/TransitIconSU.png','wb').write(base64.b64decode(open('web/sumetro-icon.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/TransitIconHF.png','wb').write(base64.b64decode(open('web/hfmetro-icon.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/TransitIconJN.png','wb').write(base64.b64decode(open('web/jnmetro-icon.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/TransitIconCS.png','wb').write(base64.b64decode(open('web/csmetro-icon.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/TransitIconKM.png','wb').write(base64.b64decode(open('web/kmmetro-icon.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/TransitIconNC.png','wb').write(base64.b64decode(open('web/ncmetro-icon.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/TransitIconHK.png','wb').write(base64.b64decode(open('web/mtrmobile-icon.b64').read()))"
# C81 multi-target dedup: the shortcut widget shows the same
# per-city transit artwork, but the appex no longer bundles its
# own TransitIcon*.png copies. The main app syncs them into the
# App Group container (icons/, WidgetTimetableSync) on launch
# and the widget loads from there, falling back to the tram
# symbol before the first sync / if the group was stripped —
# the same pattern as the 26C74 widget timetable dedup.
test ! -e "$APPEX_DIR/TransitIconBJ.png" || { echo "ERROR: appex TransitIconBJ.png present - C81 dedup regressed (widget must read the App Group copy)" >&2; exit 1; }
ls "build/Payload/Subway Tools.app"/TransitIcon*.png > /dev/null || { echo "ERROR: main bundle TransitIcon*.png missing - widget sync would have nothing to copy" >&2; exit 1; }
python3 -c "import base64; open('build/Payload/Subway Tools.app/HarbinLogo.png','wb').write(base64.b64decode(open('web/harbin/logo.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/DalianLogo.png','wb').write(base64.b64decode(open('web/dalian/logo.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/JinhuaLogo.png','wb').write(base64.b64decode(open('web/jinhua/logo.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/ChangzhouLogo.png','wb').write(base64.b64decode(open('web/changzhou/logo.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/ChongqingLogo.png','wb').write(base64.b64decode(open('web/chongqing/logo.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/ChangchunLogo.png','wb').write(base64.b64decode(open('web/changchun/logo.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/ShenzhenLogo.png','wb').write(base64.b64decode(open('web/shenzhen/logo.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/ChengduLogo.png','wb').write(base64.b64decode(open('web/chengdu/logo.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/QingdaoLogo.png','wb').write(base64.b64decode(open('web/qingdao/logo.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/ShijiazhuangLogo.png','wb').write(base64.b64decode(open('web/shijiazhuang/logo.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/TianjinLogo.png','wb').write(base64.b64decode(open('web/tianjin/logo.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/WuxiLogo.png','wb').write(base64.b64decode(open('web/wuxi/logo.b64').read()))" # Dedup: web/wuxi/logo-mark.b64 was byte-identical to logo.b64 (256x256, same SHA-256); single source for native + web (see web/build_offline.py)
python3 -c "import base64; open('build/Payload/Subway Tools.app/LuoyangLogo.png','wb').write(base64.b64decode(open('web/luoyang/logo.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/DongguanLogo.png','wb').write(base64.b64decode(open('web/dongguan/logo.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/TaiyuanLogo.png','wb').write(base64.b64decode(open('web/taiyuan/logo.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/NantongLogo.png','wb').write(base64.b64decode(open('web/nantong/logo.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/LanzhouLogo.png','wb').write(base64.b64decode(open('web/lanzhou/logo.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/HohhotLogo.png','wb').write(base64.b64decode(open('web/hohhot/logo.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/TaizhouLogo.png','wb').write(base64.b64decode(open('web/taizhou/logo.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/HongkongLogo.png','wb').write(base64.b64decode(open('web/hongkong/logo.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/XuzhouLogo.png','wb').write(base64.b64decode(open('web/xuzhou/logo.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/XiamenLogo.png','wb').write(base64.b64decode(open('web/xiamen/logo.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/WuhuLogo.png','wb').write(base64.b64decode(open('web/wuhu/logo.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/WenzhouLogo.png','wb').write(base64.b64decode(open('web/wenzhou/logo.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/UrumqiLogo.png','wb').write(base64.b64decode(open('web/urumqi/logo.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/ShaoxingLogo.png','wb').write(base64.b64decode(open('web/shaoxing/logo.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/NingboLogo.png','wb').write(base64.b64decode(open('web/ningbo/logo.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/NanningLogo.png','wb').write(base64.b64decode(open('web/nanning/logo.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/GuiyangLogo.png','wb').write(base64.b64decode(open('web/guiyang/logo.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/FoshanLogo.png','wb').write(base64.b64decode(open('web/foshan/logo.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/ChuzhouLogo.png','wb').write(base64.b64decode(open('web/chuzhou/logo.b64').read()))"
# MacauLogo: official mark, see web/macau/NOTES.md.
python3 -c "import base64; open('build/Payload/Subway Tools.app/MacauLogo.png','wb').write(base64.b64decode(open('web/macau/logo.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/GuangzhouLogo.png','wb').write(base64.b64decode(open('web/guangzhou/logo.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/NanjingLogo.png','wb').write(base64.b64decode(open('web/nanjing/logo.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/WuhanLogo.png','wb').write(base64.b64decode(open('web/wuhan/logo.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/HangzhouLogo.png','wb').write(base64.b64decode(open('web/hangzhou/logo.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/ZhengzhouLogo.png','wb').write(base64.b64decode(open('web/zhengzhou/logo.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/XianLogo.png','wb').write(base64.b64decode(open('web/xian/logo.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SuzhouLogo.png','wb').write(base64.b64decode(open('web/suzhou/logo.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/HefeiLogo.png','wb').write(base64.b64decode(open('web/hefei/logo.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/JinanLogo.png','wb').write(base64.b64decode(open('web/jinan/logo.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/ChangshaLogo.png','wb').write(base64.b64decode(open('web/changsha/logo.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/FuzhouLogo.png','wb').write(base64.b64decode(open('web/fuzhou/logo.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/KunmingLogo.png','wb').write(base64.b64decode(open('web/kunming/logo.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/NanchangLogo.png','wb').write(base64.b64decode(open('web/nanchang/logo.b64').read()))"
# Native Settings (26H08): test-line tile icons (web/seticon-*.b64 -> SetIcon*.png,
# same artwork the web Settings rows use) and formal-line glyph fallbacks
# (app/settings-icon-*.b64 -> SettingsIcon*.png).
python3 -c "import base64; open('build/Payload/Subway Tools.app/SetIconAbout.png','wb').write(base64.b64decode(open('web/seticon-about.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SetIconAppearance.png','wb').write(base64.b64decode(open('web/seticon-appearance.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SetIconBriefing.png','wb').write(base64.b64decode(open('web/seticon-briefing.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SetIconCellular.png','wb').write(base64.b64decode(open('web/seticon-cellular.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SetIconContact.png','wb').write(base64.b64decode(open('web/seticon-contact.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SetIconClearCache.png','wb').write(base64.b64decode(open('web/seticon-clearcache.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SetIconFeatures.png','wb').write(base64.b64decode(open('web/seticon-features.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SetIconFlow.png','wb').write(base64.b64decode(open('web/seticon-flow.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SetIconGeneral.png','wb').write(base64.b64decode(open('web/seticon-general.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SetIconLanguage.png','wb').write(base64.b64decode(open('web/seticon-language.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SetIconLastTrain.png','wb').write(base64.b64decode(open('web/seticon-lasttrain.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SetIconLocation.png','wb').write(base64.b64decode(open('web/seticon-location.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SetIconMileage.png','wb').write(base64.b64decode(open('web/seticon-mileage.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SetIconMoreTools.png','wb').write(base64.b64decode(open('web/seticon-moretools.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SetIconPrivacy.png','wb').write(base64.b64decode(open('web/seticon-privacy.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SetIconReserved.png','wb').write(base64.b64decode(open('web/seticon-reserved.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SetIconConstruction.png','wb').write(base64.b64decode(open('app/seticon-construction.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SetIconReservedDark.png','wb').write(base64.b64decode(open('web/seticon-reserved-dark.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SetIconSiri.png','wb').write(base64.b64decode(open('web/seticon-siri.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SetIconSiriDark.png','wb').write(base64.b64decode(open('web/seticon-siri-dark.b64').read()))"
# Dedup: SetIconSiriHeader/Dark were byte-identical to SetIconSiri/Dark
# (same web/seticon-siri*.b64 sources); SiriView header now loads the
# SetIconSiri pair directly, so no second PNG pair ships in the bundle.
python3 -c "import base64; open('build/Payload/Subway Tools.app/SetIconTest.png','wb').write(base64.b64decode(open('web/seticon-test.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SetIconPlanMap.png','wb').write(base64.b64decode(open('web/seticon-planmap.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SetIconNotice.png','wb').write(base64.b64decode(open('web/seticon-notice.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SetIconFareTip.png','wb').write(base64.b64decode(open('web/seticon-faretip.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SetIconCardFace.png','wb').write(base64.b64decode(open('web/seticon-cardface.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SetIconMapDownload.png','wb').write(base64.b64decode(open('web/seticon-mapdownload.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SetIconArchive.png','wb').write(base64.b64decode(open('web/seticon-archive.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SetIconTrafficFunction.png','wb').write(base64.b64decode(open('web/seticon-trafficfunction.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SetIconAI.png','wb').write(base64.b64decode(open('web/seticon-ai.b64').read()))"
# Commemorative card designs are NOT bundled (37 JPEGs,
# ~11.9 MiB): CardFaceRemote / template download
# web/cardface-*.b64 on demand from native-26h
# (jsDelivr primary, GitHub raw backup) and cache locally.
# Do not re-add CardFace*.jpg packaging here.
python3 -c "import base64; open('build/Payload/Subway Tools.app/SetIconCGoStudio.png','wb').write(base64.b64decode(open('web/seticon-cgostudio.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SetIconSpeedometer.png','wb').write(base64.b64decode(open('web/seticon-speedometer.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SetIconTrains.png','wb').write(base64.b64decode(open('web/seticon-trains.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SetIconTeam.png','wb').write(base64.b64decode(open('web/seticon-team.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SetIconTeamGroup.png','wb').write(base64.b64decode(open('web/seticon-team-group.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SetIconTeamTech.png','wb').write(base64.b64decode(open('web/seticon-team-tech.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SetIconTeamTest.png','wb').write(base64.b64decode(open('web/seticon-team-test.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SetIconTeamOps.png','wb').write(base64.b64decode(open('web/seticon-team-ops.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SetIconUpcoming.png','wb').write(base64.b64decode(open('web/seticon-upcoming.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SetIconWifi.png','wb').write(base64.b64decode(open('web/seticon-wifi.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SettingsIconGeneral.png','wb').write(base64.b64decode(open('app/settings-icon-general.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SettingsIconAbout.png','wb').write(base64.b64decode(open('app/settings-icon-about.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SettingsIconWhatsNew.png','wb').write(base64.b64decode(open('app/settings-icon-whatsnew.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SettingsIconUpcoming.png','wb').write(base64.b64decode(open('app/settings-icon-upcoming.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SettingsIconRanking.png','wb').write(base64.b64decode(open('app/settings-icon-ranking.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SettingsIconBriefing.png','wb').write(base64.b64decode(open('app/settings-icon-briefing.b64').read()))"
python3 -c "import base64; open('build/Payload/Subway Tools.app/SettingsIconTrains.png','wb').write(base64.b64decode(open('app/settings-icon-trains.b64').read()))"
# SoonLogo_* operator logos are not packaged: unsupported-city rows use original text badges.
python3 -c "import base64; [open('build/Payload/Subway Tools.app/TimetableIcon' + s + '.png','wb').write(base64.b64decode(open('web/timetable-icon' + s + '.b64').read())) for s in ['', '@2x', '@3x']]"
# Tab icons from user artwork (2026-12-03): 乘车 train + 备忘录 note,
# alpha-mask template PNGs extracted from the user's images.
python3 -c "import base64; [open('build/Payload/Subway Tools.app/RideIcon' + s + '.png','wb').write(base64.b64decode(open('web/ride-icon' + s + '.b64').read())) for s in ['', '@2x', '@3x']]"
python3 -c "import base64; [open('build/Payload/Subway Tools.app/NotesIcon' + s + '.png','wb').write(base64.b64decode(open('web/notes-icon' + s + '.b64').read())) for s in ['', '@2x', '@3x']]"
# 线网地图 tab icon from user artwork (2026-12-12): stacked lines,
# alpha-mask template PNG cut out from the user's image.
python3 -c "import base64; [open('build/Payload/Subway Tools.app/MapTabIcon' + s + '.png','wb').write(base64.b64decode(open('web/map-tab-icon' + s + '.b64').read())) for s in ['', '@2x', '@3x']]"
# Map locate arrow from user artwork (2026-12-04): navigation arrow,
# alpha-mask template PNG extracted from the user's image.
python3 -c "import base64; [open('build/Payload/Subway Tools.app/NavArrowIcon' + s + '.png','wb').write(base64.b64decode(open('web/navarrow-icon' + s + '.b64').read())) for s in ['', '@2x', '@3x']]"
# 建设地图 menu icon from user artwork (2026-12-12): three bars,
# alpha-mask template PNG cut out from the user's image.
python3 -c "import base64; [open('build/Payload/Subway Tools.app/PlanGeoIcon' + s + '.png','wb').write(base64.b64decode(open('web/plangeo-icon' + s + '.b64').read())) for s in ['', '@2x', '@3x']]"
# 配线图 menu icon from user artwork (2026-12-12): S-curve with
# two station rings, alpha-mask template PNG cut out from the user's image.
python3 -c "import base64; [open('build/Payload/Subway Tools.app/TrackIcon' + s + '.png','wb').write(base64.b64decode(open('web/track-icon' + s + '.b64').read())) for s in ['', '@2x', '@3x']]"

echo "== 3a. app icon asset catalog (Assets.car, dark home-screen icon) =="
# The loose icon files decoded in step 3 carry ~dark variants, but iOS
# does not honour loose-file ~dark app icons in this hand-assembled
# bundle (26D109: on device the home-screen icon stayed on the light
# artwork even with the icon appearance set to Dark). The first-class
# mechanism is a compiled asset catalog: generate a SINGLE-SIZE
# AppIcon.appiconset (light + dark luminosity appearances — actool
# drops icon appearances in All Sizes mode; proven on #225, whose
# Assets.car held only light renditions) from the same app/icons.json
# source, compile it into Assets.car with actool,
# and merge actool's icon keys into the bundle's Info.plist (its
# CFBundleIcons replaces the hand-written one — same files, now
# catalog-backed; the loose files stay as fallback). FAIL LOUDLY on
# any problem: a failed build we can fix beats silently shipping the
# broken icon again.
APP_DIR="build/Payload/Subway Tools.app"
ICON_XCASSETS="build/Assets.xcassets"
ICON_PARTIAL="$PWD/build/icon-partial.plist"
rm -rf "$ICON_XCASSETS" "$ICON_PARTIAL"
python3 app/make_iconset.py "$ICON_XCASSETS"
ACTOOL="$(xcrun -f actool || true)"
if [ -z "$ACTOOL" ] || [ ! -x "$ACTOOL" ]; then
  echo "ERROR: actool not found (xcrun -f actool failed); cannot compile the app icon catalog" >&2
  exit 1
fi
"$ACTOOL" --compile "$APP_DIR" \
  --platform iphoneos \
  --minimum-deployment-target 16.0 \
  --target-device iphone --target-device ipad \
  --app-icon AppIconBlue \
  --output-partial-info-plist "$ICON_PARTIAL" \
  "$ICON_XCASSETS"
if [ ! -f "$APP_DIR/Assets.car" ]; then
  echo "ERROR: actool produced no Assets.car in $APP_DIR" >&2
  exit 1
fi
ls -l "$APP_DIR/Assets.car"
# Verify the dark icon actually made it into the catalog (actool has
# silently dropped icon appearances before — #225 shipped light-only
# renditions). assetutil prints one {...} block per rendition; a dark
# app-icon rendition is a block naming an AppIcon* file with
# Appearance = UIAppearanceDark. (LaunchSplash26B66 also has a dark
# rendition in the same .car, so a bare UIAppearanceDark grep would
# pass even with the icon variant missing.) If assetutil itself is
# unavailable, warn loudly but do not fail the build on the check.
python3 - "$APP_DIR/Assets.car" <<'PYEOF'
import subprocess, sys
try:
    out = subprocess.run(["xcrun", "assetutil", "--info", sys.argv[1]],
                         capture_output=True, text=True)
except FileNotFoundError:
    print("WARNING: xcrun/assetutil not found; dark-icon check skipped", file=sys.stderr)
    sys.exit(0)
if out.returncode != 0:
    print("WARNING: assetutil failed (%s); dark-icon check skipped"
          % (out.stderr.strip() or out.returncode), file=sys.stderr)
    sys.exit(0)
blocks, depth, start = [], 0, None
for i, ch in enumerate(out.stdout):
    if ch == "{":
        if depth == 0:
            start = i
        depth += 1
    elif ch == "}":
        depth -= 1
        if depth == 0 and start is not None:
            blocks.append(out.stdout[start:i + 1])
            start = None
if not any("AppIconBlue" in b and "UIAppearanceDark" in b for b in blocks):
    sys.exit("ERROR: Assets.car has no dark AppIconBlue rendition "
             "(actool dropped the dark appearance again)")
print("verified: Assets.car contains a dark AppIconBlue rendition")
PYEOF
python3 - "$APP_DIR/Info.plist" "$ICON_PARTIAL" <<'PYEOF'
import plistlib, sys
app_plist_path, partial_path = sys.argv[1], sys.argv[2]
with open(partial_path, "rb") as f:
    partial = plistlib.load(f)
merged = {}
for key in ("CFBundleIcons", "CFBundleIcons~ipad", "CFBundleIconName"):
    if key in partial:
        merged[key] = partial[key]
primary = (merged.get("CFBundleIcons") or {}).get("CFBundlePrimaryIcon") or {}
if primary.get("CFBundleIconName") != "AppIconBlue":
    sys.exit("ERROR: actool partial plist lacks CFBundleIcons > CFBundlePrimaryIcon > CFBundleIconName == 'AppIconBlue': %r" % (partial,))
alternates = (merged.get("CFBundleIcons") or {}).get("CFBundleAlternateIcons") or {}
if alternates:
    sys.exit("ERROR: actool partial plist carries alternate icons %r - blue primary build ships none (pink/BlueIcon retired)" % (sorted(alternates),))
with open(app_plist_path, "rb") as f:
    app_plist = plistlib.load(f)
app_plist.update(merged)
with open(app_plist_path, "wb") as f:
    plistlib.dump(app_plist, f)
print("merged icon keys into the bundle Info.plist:", ", ".join(sorted(merged)))
PYEOF

# Blue primary restored (user 2026-12-27): loose fallback
# icons decoded from app/icons.json in step 3 are already
# the blue artwork; verify the 1024 masters byte-for-byte
# against icons.json and every loose size, so no surface
# (TestFlight list, Settings, fallback) can show pink.
python3 - <<'PYEOF2'
import base64, hashlib, json, pathlib, struct, sys
app = pathlib.Path("build/Payload/Subway Tools.app")
data = json.loads(pathlib.Path("app/icons.json").read_text(encoding="utf-8"))
for name in ("AppIcon1024.png", "AppIcon1024~dark.png"):
    want = hashlib.sha256(base64.b64decode(data[name])).hexdigest()
    got = hashlib.sha256((app / name).read_bytes()).hexdigest()
    if want != got:
        sys.exit("ERROR: loose %s is not the blue master" % name)
for name, px in (("AppIcon60x60@3x.png", 180),
                 ("AppIcon83.5x83.5@2x.png", 167),
                 ("AppIcon76x76@2x.png", 152),
                 ("AppIcon60x60@2x.png", 120),
                 ("AppIcon29x29@3x.png", 87),
                 ("AppIcon40x40@2x.png", 80)):
    for variant in (name, name[:-4] + "~dark.png"):
        raw = (app / variant).read_bytes()
        w, h = struct.unpack(">II", raw[16:24])
        if (w, h) != (px, px):
            sys.exit("ERROR: %s is %dx%d, expected %d" % (variant, w, h, px))
print("verified: loose primary icons are the blue artwork, all sizes")
# 26C93 icon-cache bust: mirror every loose icon under the
# AppIconBlue name the renamed catalog set declares, so
# CFBundleIconFiles (AppIconBlue60x60 / 76x76) resolve and
# ASC extracts the blue artwork under a fresh asset name.
import shutil
for f in sorted(app.glob("AppIcon*.png")):
    shutil.copyfile(f, app / ("AppIconBlue" + f.name[len("AppIcon"):]))
print("mirrored loose icons as AppIconBlue*")
PYEOF2

# Watch icon catalog: same 1024 master (app/icons.json), single-
# size watchOS entry, compiled into the Watch bundle. Unlike
# the iPhone icon above this is warn-only: the watch packaging
# is new and unverified on device, and a missing watch icon
# must not take the whole IPA down with it — the loose master
# PNG rides along as fallback either way.
python3 -c "import base64,json; open('$WATCH_DIR/AppIcon1024.png','wb').write(base64.b64decode(json.load(open('app/icons.json'))['AppIcon1024.png']))"  # blue primary, synced with iPhone
WATCH_XCASSETS="build/WatchAssets.xcassets"
WATCH_PARTIAL="$PWD/build/watch-icon-partial.plist"
rm -rf "$WATCH_XCASSETS" "$WATCH_PARTIAL"
mkdir -p "$WATCH_XCASSETS/AppIcon.appiconset"
cp "$WATCH_DIR/AppIcon1024.png" "$WATCH_XCASSETS/AppIcon.appiconset/AppIcon.png"
cat > "$WATCH_XCASSETS/AppIcon.appiconset/Contents.json" <<'JSONEOF'
{"images":[{"filename":"AppIcon.png","idiom":"universal","platform":"watchos","size":"1024x1024"}],"info":{"author":"xcode","version":1}}
JSONEOF
"$ACTOOL" --compile "$WATCH_DIR" \
  --platform watchos \
  --minimum-deployment-target 10.0 \
  --target-device watch \
  --app-icon AppIcon \
  --output-partial-info-plist "$WATCH_PARTIAL" \
  "$WATCH_XCASSETS" \
  || echo "WARNING: watch actool failed - Watch app ships with the loose icon only"
if [ -f "$WATCH_DIR/Assets.car" ] && [ -f "$WATCH_PARTIAL" ]; then
  python3 - "$WATCH_DIR/Info.plist" "$WATCH_PARTIAL" <<'PYEOF'
import plistlib, sys
with open(sys.argv[2], "rb") as f:
    partial = plistlib.load(f)
merged = {k: partial[k] for k in ("CFBundleIcons", "CFBundleIconName") if k in partial}
if merged:
    with open(sys.argv[1], "rb") as f:
        plist = plistlib.load(f)
    plist.update(merged)
    with open(sys.argv[1], "wb") as f:
        plistlib.dump(plist, f)
    print("merged watch icon keys into the Watch Info.plist:", ", ".join(sorted(merged)))
PYEOF
  ls -l "$WATCH_DIR/Assets.car"
else
  echo "WARNING: no Watch Assets.car - watch icon may show as placeholder"
fi

echo "== 3d. App Group entitlements (ad-hoc sign both binaries) =="
# 26C74: dsymutil+strip already ran per target right after
# each compile (2/2b/2d/2e, appex after the header patch);
# signing here is the LAST mutation of every binary, so no
# strip or patch can invalidate a signature or the outer
# CodeResources seal.
# In-app widget station pick (user 2026-12-02): the station detail
# page writes the picked station into the App Group suite
# group.com.SubwayLite.Au and the first/last-train widget
# reads it first (StaticWidgetStationStore; falls back to its own
# defaults when the group is absent). This build ships UNSIGNED
# (the user re-signs with their own tool), so the entitlements
# have to ride inside the binaries' code signatures for the
# re-signing tool to see and keep them: ad-hoc-sign (identity "-")
# the appex binary first, then the app binary, each with its
# .entitlements file. The appex is signed AFTER the
# MH_APP_EXTENSION_SAFE patch in 2b (codesign does not clear that
# header flag). FAIL THE BUILD if either binary ends up without
# the application-groups entitlement in its signature.
codesign -f -s - --entitlements app/SubwayTools.entitlements "$APPEX_DIR/LiveActivityWidget" # dedup: identical App Group entitlements, single source
# The intents appex gets the same entitlements so its handler
# can read the App Group suite for the edit panel's default
# city/station when the group survives re-signing; when it
# does not, the handler falls back to its built-in defaults.
# (Not in the verification loop below: the group is
# best-effort for this appex, load-bearing only for the
# app/widget pair.)
codesign -f -s - --entitlements app/SubwayTools.entitlements "$INTENTS_APPEX_DIR/WidgetIntents"
# Watch companion binary BEFORE the main binary (2026-12-13,
# 26A71 report): signing a bundle's main executable seals the
# bundle and writes _CodeSignature/CodeResources hashing every
# nested file, including the Watch binary. The Watch binary
# used to be signed AFTER the main one, so its embedded
# signature mutated it after the outer seal was computed and
# the outer CodeResources hash for
# Watch/Subway Lite Watch.app/Subway Lite Watch was stale
# (the one mismatch in 690 entries; the appex binaries, signed
# before the main binary, matched). Nested bundles first,
# main binary LAST — nothing may mutate the bundle after it.
# Same App Group entitlements, same ad-hoc recipe, so a
# re-signing tool sees and can keep them. (Whether the user's
# signing tool preserves/signs the Watch bundle at all is
# unverified — see the 2e notes.)
codesign -f -s - --entitlements app/SubwayTools.entitlements "$WATCH_DIR/Subway Lite Watch"
codesign -f -s - --entitlements app/SubwayTools.entitlements "$APP_DIR/SubwayLite"
# Guard the ordering above: if the outer seal exists, its
# recorded SHA-256 for the Watch binary must match the file
# on disk. (Unsigned/ad-hoc test package: empty CMS payload
# is expected and is NOT checked here — only seal freshness.)
APP_DIR="$APP_DIR" python3 - <<'PYEOF'
import hashlib, os, plistlib, sys
app = os.environ.get("APP_DIR", "build/Payload/Subway Tools.app")
cr_path = os.path.join(app, "_CodeSignature", "CodeResources")
if not os.path.exists(cr_path):
    print("no outer CodeResources (unsealed bundle) - seal check skipped")
    sys.exit(0)
with open(cr_path, "rb") as f:
    cr = plistlib.load(f)
rel = "Watch/Subway Lite Watch.app/Subway Lite Watch"
entry = (cr.get("files2") or {}).get(rel)
if entry is None:
    print("ERROR: outer CodeResources has no entry for " + rel, file=sys.stderr)
    sys.exit(1)
recorded = entry.get("hash2") if isinstance(entry, dict) else None
if recorded is None:
    print("outer CodeResources entry has no SHA-256 - seal check skipped")
    sys.exit(0)
with open(os.path.join(app, rel), "rb") as f:
    actual = hashlib.sha256(f.read()).digest()
if actual != recorded:
    print("ERROR: outer CodeResources SHA-256 for the Watch binary is stale "
          "(nested bundle mutated after the main binary was signed)", file=sys.stderr)
    sys.exit(1)
print("outer CodeResources Watch-binary SHA-256 verified fresh")
PYEOF
for bin in "$APPEX_DIR/LiveActivityWidget" "$APP_DIR/SubwayLite" "$WATCH_DIR/Subway Lite Watch"; do
  codesign -d --entitlements - "$bin" 2>/dev/null | grep -q "group.com.SubwayLite.Au" || { echo "ERROR: $bin lacks the App Group entitlement after ad-hoc signing" >&2; exit 1; }
  echo "verified App Group entitlement embedded in: $bin"
done

echo "== 4. package IPA =="
cd build
# NOTE: the workflow's Upload IPA step (.github/workflows/build-ipa.yml on
# GitHub) uploads artifact 'Subway Tools' from build/Subway Tools.ipa
# (test/structure branch: package name is the plain app name, matching the
# test-branch workflow path) — keep this name in sync with it.
zip -r -y "Subway Tools.ipa" Payload
ls -l "Subway Tools.ipa"
# FINAL PACKAGE GATE (Duo test 2026-12-18: island/lock-screen
# UI missing, PlugIns reported empty). The appex builds above
# already fail if a binary is missing, but nothing verified
# the SHIPPED zip actually contains them — a signing/export
# step downstream that strips PlugIns would otherwise pass
# silently. Fail the build if the IPA lacks either appex
# (binary + Info.plist) or the Watch companion. Bundle IDs
# must stay com.SubwayLite.Au.LiveActivityWidget /
# .WidgetIntents / .watchkitapp, matching the Developer
# App IDs + profiles created 2026-12-14; if a future export
# strips them for a missing profile, this gate names it
# instead of shipping a widget-less package.
python3 - <<'PYEOF'
import sys, zipfile
names = set(zipfile.ZipFile("Subway Tools.ipa").namelist())
app = "Payload/Subway Tools.app/"
required = [
    app + "SubwayLite",
    app + "PlugIns/LiveActivityWidget.appex/LiveActivityWidget",
    app + "PlugIns/LiveActivityWidget.appex/Info.plist",
    app + "PlugIns/WidgetIntents.appex/WidgetIntents",
    app + "PlugIns/WidgetIntents.appex/Info.plist",
    app + "Watch/Subway Lite Watch.app/Subway Lite Watch",
    app + "Watch/Subway Lite Watch.app/Info.plist",
]
missing = [r for r in required if r not in names]
if app + "Subway Tools" in names:
    print("ERROR: IPA still contains the old Subway Tools executable",
          file=sys.stderr)
    sys.exit(1)
# 26C74 gates: dSYMs live in build/dsyms and must never enter
# the IPA; the widget appex carries timetable/index.json only
# (per-city tables come from the App Group sync at runtime).
dsyms = [n for n in names if ".dSYM" in n]
if dsyms:
    print("ERROR: IPA contains dSYM files:", file=sys.stderr)
    for d in dsyms:
        print("  " + d, file=sys.stderr)
    sys.exit(1)
appex_tt = sorted(n for n in names
                  if n.startswith(app + "PlugIns/LiveActivityWidget.appex/timetable/")
                  and not n.endswith("/"))
if appex_tt != [app + "PlugIns/LiveActivityWidget.appex/timetable/index.json"]:
    print("ERROR: widget appex timetable/ must contain index.json only, got:",
          file=sys.stderr)
    for n in appex_tt:
        print("  " + n, file=sys.stderr)
    sys.exit(1)
print("IPA gates verified: no dSYM inside, widget appex timetable is index.json only")
if missing:
    print("ERROR: IPA is missing embedded extensions:", file=sys.stderr)
    for m in missing:
        print("  " + m, file=sys.stderr)
    sys.exit(1)
print("IPA embedded extensions verified: LiveActivityWidget.appex, "
      "WidgetIntents.appex, Watch companion")
PYEOF
unzip -l "Subway Tools.ipa"
