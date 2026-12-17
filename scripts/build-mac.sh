#!/usr/bin/env bash
# Builds Voxa for Apple Silicon macOS: compiles the native helper, packages the
# app, ad-hoc signs it, and creates a drag-to-Applications DMG.
set -euo pipefail
cd "$(dirname "$0")/.."

bash scripts/build-helper.sh
CSC_IDENTITY_AUTO_DISCOVERY=false npx electron-builder --mac --arm64 --dir

APP="dist/mac-arm64/Voxa.app"
codesign --force --sign - --entitlements build/entitlements.mac.plist "$APP/Contents/Resources/bin/voxa-keys"
codesign --force --deep --sign - --entitlements build/entitlements.mac.plist "$APP"
codesign --verify --deep --strict "$APP"

VERSION="$(node -p "require('./package.json').version")"
OUT="dist/Voxa-${VERSION}-arm64.dmg"
STAGE="$(mktemp -d "${TMPDIR:-/tmp}/voxa-dmg.XXXXXX")"
trap 'rm -rf "$STAGE"' EXIT
cp -R "$APP" "$STAGE/"
ln -s /Applications "$STAGE/Applications"
rm -f "$OUT"
hdiutil create -volname "Voxa" -srcfolder "$STAGE" -ov -format UDZO "$OUT" >/dev/null
echo "Built $OUT"
