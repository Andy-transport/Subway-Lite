#!/bin/sh
# Xcode Cloud post-clone hook. The real build is build.sh, invoked by
# the SubwayLiteCloud target's Run Script phase; this hook only
# verifies the checkout shape and executable bits early.
set -eu

echo "== Xcode Cloud post-clone =="
echo "workflow: ${CI_WORKFLOW:-<unset>}"
echo "scheme: ${CI_XCODE_SCHEME:-<unset>}"
echo "repository: ${CI_PRIMARY_REPOSITORY_PATH:-<unset>}"
xcodebuild -version

REPO="${CI_PRIMARY_REPOSITORY_PATH:-}"
if [ -z "$REPO" ] || [ ! -d "$REPO" ]; then
  echo "error: CI_PRIMARY_REPOSITORY_PATH is not a directory: $REPO" >&2
  exit 1
fi

for path in \
  "build.sh" \
  "Metro_const_extract_protocols.json" \
  "SubwayLiteCloud.xcodeproj/project.pbxproj" \
  "SubwayLiteCloud.xcodeproj/xcshareddata/xcschemes/SubwayLiteCloud.xcscheme" \
  "XcodeCloudStub/build-real-app.sh" \
  "app/Info.plist" \
  "web/template.html"
do
  if [ ! -e "$REPO/$path" ]; then
    echo "error: required checkout file missing: $path" >&2
    exit 1
  fi
done

# The committed executable bit is the real requirement; chmod here is
# only a belt-and-braces fix for the ephemeral checkout.
chmod +x "$REPO/build.sh" "$REPO/XcodeCloudStub/build-real-app.sh" \
  "$REPO/ci_scripts/ci_post_clone.sh" \
  "$REPO/ci_scripts/ci_pre_xcodebuild.sh" \
  "$REPO/ci_scripts/ci_post_xcodebuild.sh"

echo "checkout looks complete; build.sh will run in the archive build phase"
