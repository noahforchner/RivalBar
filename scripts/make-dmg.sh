#!/bin/bash
# Baut die App und verpackt sie als dist/RivalBar-<Version>.dmg.
# Optional mit Apple-Entwicklerkonto: SIGN_IDENTITY (siehe build.sh) und NOTARY_PROFILE
# (Name eines mit "xcrun notarytool store-credentials" angelegten Profils).
set -euo pipefail
cd "$(dirname "$0")/.."

bash scripts/build.sh
VERSION="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' Resources/Info.plist)"
DMG="dist/RivalBar-$VERSION.dmg"
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT

mkdir -p dist
ditto build/RivalBar.app "$STAGE/RivalBar.app"
ln -s /Applications "$STAGE/Applications"
hdiutil create -volname "RivalBar $VERSION" -srcfolder "$STAGE" -format UDZO -ov "$DMG"

if [ -n "${SIGN_IDENTITY:-}" ]; then
  codesign --timestamp --sign "$SIGN_IDENTITY" "$DMG"
  if [ -n "${NOTARY_PROFILE:-}" ]; then
    xcrun notarytool submit "$DMG" --keychain-profile "$NOTARY_PROFILE" --wait
    xcrun stapler staple "$DMG"
  fi
fi
hdiutil verify -quiet "$DMG"
(cd dist && shasum -a 256 "$(basename "$DMG")" | tee "$(basename "$DMG").sha256")
echo "Fertig: $DMG"
