#!/bin/sh
# Xcode Cloud pre-xcodebuild hook: fail fast on a misconfigured
# workflow before spending compute hours. No sudo, no installs.
set -eu

echo "== Xcode Cloud pre-xcodebuild =="
echo "action: ${CI_XCODEBUILD_ACTION:-<unset>}"
echo "scheme: ${CI_XCODE_SCHEME:-<unset>}"
echo "build number: ${CI_BUILD_NUMBER:-<unset>}"
xcodebuild -version
echo "iOS SDK: $(xcrun -sdk iphoneos --show-sdk-version)"

if [ "${CI_XCODEBUILD_ACTION:-}" = "archive" ] && \
   [ "${CI_XCODE_SCHEME:-}" != "SubwayLiteCloud" ]; then
  echo "error: archive action must use scheme SubwayLiteCloud, got ${CI_XCODE_SCHEME:-<unset>}" >&2
  exit 1
fi

# build.sh accepts release Xcode 27.2/27.3 in Xcode Cloud and refuses
# anything else; surface the same check here with a clearer message.
XCODE_ACTUAL=$(xcodebuild -version | head -n 1 | awk '{print $2}')
WANT="${METRO_XCODE_VERSION:-27.2 27.3}"
case " $WANT " in
  *" $XCODE_ACTUAL "*) echo "Xcode $XCODE_ACTUAL accepted" ;;
  *)
    echo "error: workflow selected Xcode $XCODE_ACTUAL, expected one of [$WANT]" >&2
    echo "Set Workflow > Environment > Xcode to a release 27.2/27.3 version." >&2
    exit 1
    ;;
esac
