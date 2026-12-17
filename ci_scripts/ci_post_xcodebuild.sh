#!/bin/sh
# Xcode Cloud post-xcodebuild hook.
#
# The archive's .app is already the real app: the target's Run Script
# phase ran ../build.sh and replaced the placeholder product before
# Xcode archived it. This hook verifies that (so a placeholder can
# never pass silently), packages Payload/<app> as an IPA, and stores
# the IPA inside the .xcarchive bundle, which is the downloadable
# artifact. Files a custom script creates elsewhere are deleted by
# Xcode Cloud and are not artifacts.
#
# Optional escape hatch: if the workflow defines the secret
# environment variable METRO_IPA_UPLOAD_URL, the IPA is also uploaded
# with an HTTP PUT (curl -T). METRO_IPA_UPLOAD_TOKEN, if set, is sent
# as a Bearer token. Neither value is printed.
set -eu

if [ "${CI_XCODEBUILD_ACTION:-}" != "archive" ]; then
  echo "not an archive action (${CI_XCODEBUILD_ACTION:-<unset>}); skipping IPA packaging"
  exit 0
fi

if [ -n "${CI_XCODEBUILD_EXIT_CODE:-}" ] && [ "$CI_XCODEBUILD_EXIT_CODE" != "0" ]; then
  echo "xcodebuild failed with exit code $CI_XCODEBUILD_EXIT_CODE; not packaging an IPA" >&2
  exit 0
fi

ARCHIVE="${CI_ARCHIVE_PATH:-}"
if [ -z "$ARCHIVE" ] || [ ! -d "$ARCHIVE" ]; then
  echo "error: CI_ARCHIVE_PATH is not a directory: $ARCHIVE" >&2
  exit 1
fi

# CI_ARCHIVE_PATH normally points at the .xcarchive bundle itself.
# Tolerate an export folder containing one .xcarchive.
if [ ! -d "$ARCHIVE/Products/Applications" ]; then
  FOUND=$(find "$ARCHIVE" -maxdepth 2 -type d -name '*.xcarchive' | head -n 1)
  if [ -n "$FOUND" ]; then
    ARCHIVE="$FOUND"
  fi
fi

APP="$ARCHIVE/Products/Applications/Subway Tools.app"
if [ ! -d "$APP" ]; then
  echo "error: archived app missing at $APP" >&2
  find "$ARCHIVE" -maxdepth 4 -print >&2 || true
  exit 1
fi

plist_get() {
  if [ -x /usr/libexec/PlistBuddy ]; then
    /usr/libexec/PlistBuddy -c "Print :$2" "$1"
  else
    python3 -c 'import plistlib,sys; print(plistlib.load(open(sys.argv[1],"rb"))[sys.argv[2]])' "$1" "$2"
  fi
}

copy_bundle() {
  if command -v ditto >/dev/null 2>&1; then
    ditto "$1" "$2"
  else
    cp -R "$1" "$2"
  fi
}

BUNDLE_ID=$(plist_get "$APP/Info.plist" CFBundleIdentifier)
SHORT_VERSION=$(plist_get "$APP/Info.plist" CFBundleShortVersionString)
BUNDLE_VERSION=$(plist_get "$APP/Info.plist" CFBundleVersion)
TRAIN_BUILD=$(plist_get "$APP/Info.plist" MetroTrainBuild)
echo "archived app: $BUNDLE_ID $SHORT_VERSION ($BUNDLE_VERSION, train $TRAIN_BUILD)"

if [ "$BUNDLE_ID" != "com.SubwayLite.Au" ]; then
  echo "error: unexpected bundle id in archive: $BUNDLE_ID" >&2
  exit 1
fi
test -x "$APP/Subway Tools" || { echo "error: archived executable missing/not executable" >&2; exit 1; }
test -f "$APP/Metadata.appintents/extract.actionsdata" || {
  echo "error: placeholder or incomplete app archived (no App Intents metadata)" >&2; exit 1;
}
test -d "$APP/PlugIns/LiveActivityWidget.appex" || {
  echo "error: LiveActivityWidget.appex missing from archived app" >&2; exit 1;
}
test -d "$APP/PlugIns/WidgetIntents.appex" || {
  echo "error: WidgetIntents.appex missing from archived app" >&2; exit 1;
}
WATCH_APP="$APP/Watch/Subway Lite Watch.app"
test -d "$WATCH_APP" || { echo "error: Watch companion missing from archived app" >&2; exit 1; }
WATCH_VERSION=$(plist_get "$WATCH_APP/Info.plist" CFBundleVersion)
if [ "$WATCH_VERSION" != "$BUNDLE_VERSION" ]; then
  echo "error: Watch CFBundleVersion $WATCH_VERSION != app $BUNDLE_VERSION" >&2
  exit 1
fi

IPA_NAME="Subway-Lite-${SHORT_VERSION}-${TRAIN_BUILD}.ipa"
IPA_PATH="$ARCHIVE/$IPA_NAME"
STAGE=$(mktemp -d "${TMPDIR:-/tmp}/metro-ipa.XXXXXX")
trap 'rm -rf "$STAGE"' EXIT INT TERM
mkdir -p "$STAGE/Payload"
copy_bundle "$APP" "$STAGE/Payload/Subway Tools.app"
rm -f "$IPA_PATH"
(cd "$STAGE" && zip -r -y -q "$IPA_PATH" Payload)
test -s "$IPA_PATH" || { echo "error: IPA was not created at $IPA_PATH" >&2; exit 1; }

echo "IPA stored inside archive: $IPA_PATH"
ls -l "$IPA_PATH"
shasum -a 256 "$IPA_PATH"
unzip -l "$IPA_PATH" | head -n 30

if [ -n "${METRO_IPA_UPLOAD_URL:-}" ]; then
  echo "uploading IPA to configured METRO_IPA_UPLOAD_URL (value redacted)"
  if [ -n "${METRO_IPA_UPLOAD_TOKEN:-}" ]; then
    curl --fail --silent --show-error \
      -H "Authorization: Bearer $METRO_IPA_UPLOAD_TOKEN" \
      -T "$IPA_PATH" "$METRO_IPA_UPLOAD_URL"
  else
    curl --fail --silent --show-error \
      -T "$IPA_PATH" "$METRO_IPA_UPLOAD_URL"
  fi
  echo "IPA upload complete"
fi
