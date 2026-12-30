#!/bin/bash
# Build a Release Voxa.app (native SwiftUI) and package it as a distributable DMG in dist/.
set -euo pipefail

cd "$(dirname "$0")/.."

if [ ! -d Voxa.xcodeproj ] || [ project.yml -nt Voxa.xcodeproj/project.pbxproj ]; then
  xcodegen generate >/dev/null
fi

xcodebuild -project Voxa.xcodeproj -scheme Voxa -configuration Release -derivedDataPath build-release build >/tmp/voxa-release-build.log 2>&1 || {
  tail -40 /tmp/voxa-release-build.log
  exit 1
}

APP="build-release/Build/Products/Release/Voxa.app"
VERSION=$(/usr/libexec/PlistBuddy -c "Print CFBundleShortVersionString" "$APP/Contents/Info.plist")
mkdir -p dist

STAGE=$(mktemp -d)
cp -R "$APP" "$STAGE/Voxa.app"
ln -s /Applications "$STAGE/Applications"

DMG="dist/Voxa-$VERSION-arm64.dmg"
rm -f "$DMG"
hdiutil create -volname "Voxa $VERSION" -srcfolder "$STAGE" -ov -format UDZO "$DMG" >/dev/null
rm -rf "$STAGE"

echo "Created $DMG"
