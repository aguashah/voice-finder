#!/bin/zsh
# Build, install and launch on the simulator in build/udid. Extra args go to the app, e.g. scripts/sim.sh -demoData -tabSongs
set -e
cd "$(dirname "$0")/.."
U=$(cat build/udid)
xcodebuild -project VoiceFinder.xcodeproj -scheme VoiceFinder -destination "id=$U" -derivedDataPath build/dd build -quiet 2>&1 | grep -E "error|warning: [^M]" || true
xcrun simctl install $U build/dd/Build/Products/Debug-iphonesimulator/VoiceFinder.app
xcrun simctl terminate $U com.slicingreaper.voicefinder 2>/dev/null || true
xcrun simctl launch $U com.slicingreaper.voicefinder "$@" >/dev/null
