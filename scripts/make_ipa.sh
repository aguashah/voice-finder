#!/bin/zsh
# Builds an unsigned Release .ipa for sideloading (AltStore / SideStore re-sign it with the friend's own Apple ID).
# Output: build/ipa/VoiceFinder-<version>.ipa
set -e
cd "$(dirname "$0")/.."
rm -rf build/ipa
xcodebuild -project VoiceFinder.xcodeproj -scheme VoiceFinder -configuration Release \
  -destination 'generic/platform=iOS' -derivedDataPath build/ipa-dd \
  CODE_SIGNING_ALLOWED=NO CODE_SIGNING_REQUIRED=NO CODE_SIGN_IDENTITY="" build -quiet
APP=build/ipa-dd/Build/Products/Release-iphoneos/VoiceFinder.app
V=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$APP/Info.plist")
mkdir -p build/ipa/Payload
cp -R "$APP" build/ipa/Payload/
(cd build/ipa && zip -qry "VoiceFinder-$V.ipa" Payload && rm -rf Payload)
echo "build/ipa/VoiceFinder-$V.ipa"
