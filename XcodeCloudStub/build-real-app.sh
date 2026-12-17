#!/bin/sh
# Xcode build phase: run the existing bare-swiftc pipeline (build.sh)
# and replace the placeholder product with the real app bundle.
#
# Why not ci_post_xcodebuild.sh alone? Files created by Xcode Cloud
# custom scripts are deleted and are not downloadable artifacts.
# The real app therefore has to be inside the .app that Xcode itself
# archives; ci_post_xcodebuild.sh then verifies the archive and
# packages an IPA copy inside the .xcarchive.
set -eu

: "${SRCROOT:?SRCROOT is required}"
: "${TARGET_BUILD_DIR:?TARGET_BUILD_DIR is required}"
: "${WRAPPER_NAME:?WRAPPER_NAME is required}"
: "${DERIVED_FILE_DIR:?DERIVED_FILE_DIR is required}"

REAL_APP_REL="build/Payload/Subway Tools.app"
REAL_IPA_REL="build/Subway Tools.ipa"
DEST_APP="$TARGET_BUILD_DIR/$WRAPPER_NAME"

# Work on a copy under DerivedData: build.sh writes build/,
# web/offline/ and web/vendor/, and the checked-out source tree in
# Xcode Cloud must not be assumed writable. Root-level IPAs and old
# verification bundles are not build inputs and are excluded.
WORK="$DERIVED_FILE_DIR/metro-real-build"
rm -rf "$WORK"
mkdir -p "$WORK"

echo "== Xcode Cloud stub: staging sources for build.sh =="
/usr/bin/rsync -a \
  --exclude 'build/' \
  --exclude 'web/offline/' \
  --exclude 'web/vendor/' \
  --exclude '__pycache__/' \
  "$SRCROOT/app" "$SRCROOT/web" "$WORK/"
cp "$SRCROOT/build.sh" "$WORK/build.sh"
cp "$SRCROOT/Metro_const_extract_protocols.json" "$WORK/Metro_const_extract_protocols.json"
chmod +x "$WORK/build.sh"

echo "== Xcode Cloud stub: running existing build.sh =="
cd "$WORK"
/bin/bash ./build.sh

REAL_APP="$WORK/$REAL_APP_REL"
REAL_IPA="$WORK/$REAL_IPA_REL"
test -d "$REAL_APP" || { echo "error: real app missing at $REAL_APP" >&2; exit 1; }
test -x "$REAL_APP/Subway Tools" || { echo "error: real executable missing/not executable" >&2; exit 1; }
test -f "$REAL_APP/Info.plist" || { echo "error: real Info.plist missing" >&2; exit 1; }
test -f "$REAL_APP/Metadata.appintents/extract.actionsdata" || {
  echo "error: App Intents metadata missing from real app" >&2; exit 1;
}
test -d "$REAL_APP/PlugIns/LiveActivityWidget.appex" || {
  echo "error: LiveActivityWidget.appex missing from real app" >&2; exit 1;
}
test -d "$REAL_APP/PlugIns/WidgetIntents.appex" || {
  echo "error: WidgetIntents.appex missing from real app" >&2; exit 1;
}
test -d "$REAL_APP/Watch/Subway Lite Watch.app" || {
  echo "error: Watch companion missing from real app" >&2; exit 1;
}
test -s "$REAL_IPA" || { echo "error: build.sh IPA missing/empty at $REAL_IPA" >&2; exit 1; }

if [ -x /usr/libexec/PlistBuddy ]; then
  BUNDLE_ID=$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$REAL_APP/Info.plist")
else
  BUNDLE_ID=$(python3 -c 'import plistlib,sys; print(plistlib.load(open(sys.argv[1],"rb"))["CFBundleIdentifier"])' "$REAL_APP/Info.plist")
fi
if [ "$BUNDLE_ID" != "com.SubwayLite.Au" ]; then
  echo "error: unexpected real bundle id: $BUNDLE_ID" >&2
  exit 1
fi

echo "== Xcode Cloud stub: replacing placeholder product =="
echo "real: $REAL_APP"
echo "dest: $DEST_APP"
rm -rf "$DEST_APP"
mkdir -p "$(dirname "$DEST_APP")"
if command -v ditto >/dev/null 2>&1; then
  ditto "$REAL_APP" "$DEST_APP"
else
  cp -R "$REAL_APP" "$DEST_APP"
fi
test -x "$DEST_APP/Subway Tools" || { echo "error: archived executable missing/not executable" >&2; exit 1; }

# Keep the exact IPA produced by build.sh beside the products for
# local Xcode runs. In Xcode Cloud the downloadable artifact is the
# .xcarchive; ci_post_xcodebuild.sh re-zips Payload from the archived
# real app and stores that IPA inside the archive bundle.
cp "$REAL_IPA" "$TARGET_BUILD_DIR/Subway Tools.ipa"
echo "real app installed into Xcode product; IPA: $TARGET_BUILD_DIR/Subway Tools.ipa"
