#!/bin/bash
set -e
cd "$(dirname "$0")"
xcodebuild -version
rm -rf work build
git clone https://github.com/34306/jinsb work
cd work
git checkout 388ee8c
git apply ../jinsb-progress.patch
sed -i '' 's/CURRENT_PROJECT_VERSION = 1;/CURRENT_PROJECT_VERSION = 3;/g' jinsb.xcodeproj/project.pbxproj
grep -n "CURRENT_PROJECT_VERSION" jinsb.xcodeproj/project.pbxproj
grep -q "CURRENT_PROJECT_VERSION = 3;" jinsb.xcodeproj/project.pbxproj
tools/make_source.py source --inline jinsb/default_source.json
tools/make_stay.py
xcodebuild -project jinsb.xcodeproj -scheme jinsb -configuration Debug -sdk iphoneos -derivedDataPath build \
  DEVELOPMENT_TEAM= PRODUCT_BUNDLE_IDENTIFIER=com.34306.jinsb ARCHS=arm64e ONLY_ACTIVE_ARCH=NO \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY= \
  build
APP=$(find build/Build/Products -maxdepth 2 -name "jinsb.app" | head -n 1)
echo "APP=$APP"; test -n "$APP"; file "$APP/jinsb"
mkdir -p ../build/Payload
cp -R "$APP" ../build/Payload/
cd ../build
zip -r -y Duo-Pro-1.0.ipa Payload >/dev/null
ls -l Duo-Pro-1.0.ipa
shasum -a 256 Duo-Pro-1.0.ipa
echo "OK Duo Pro 1.0 (3) IPA built"
