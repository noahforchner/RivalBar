#!/bin/bash
# Baut build/RivalBar.app fuer Apple Silicon und Intel und prueft die Befehlsbytes.
# Optional: SIGN_IDENTITY="Developer ID Application: ..." fuer eine Signatur mit Apple-Zertifikat.
set -euo pipefail
cd "$(dirname "$0")/.."

if ! xcrun --find swiftc >/dev/null 2>&1; then
  echo "Es fehlen Apples Entwicklerwerkzeuge. Bitte einmal ausfuehren: xcode-select --install"
  exit 1
fi

APP="build/RivalBar.app"
rm -rf "$APP" build/obj
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" build/obj

for arch in arm64 x86_64; do
  echo "Baue RivalBar ($arch) ..."
  xcrun swiftc -O -swift-version 5 -parse-as-library -target "$arch-apple-macos13.0" \
    Sources/*.swift -o "build/obj/RivalBar-$arch"
done
lipo -create build/obj/RivalBar-arm64 build/obj/RivalBar-x86_64 -output "$APP/Contents/MacOS/RivalBar"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns LICENSE LICENSE-mousework.txt "$APP/Contents/Resources/"

if [ -n "${SIGN_IDENTITY:-}" ]; then
  codesign --force --options runtime --timestamp --sign "$SIGN_IDENTITY" "$APP"
else
  codesign --force --sign - "$APP"
fi
codesign --verify --strict "$APP"
"$APP/Contents/MacOS/RivalBar" --selftest
