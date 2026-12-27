#!/bin/bash
# Mole.app lokaal bouwen op een Apple Silicon Mac (macOS 13+).
# Vereist alleen de Command Line Tools (swiftc), geen volledige Xcode.
set -euo pipefail
cd "$(dirname "$0")"

echo "Logica-tests draaien..."
swiftc MoleLogic.swift tests/LogicTests.swift -o /tmp/mole-logic-tests
/tmp/mole-logic-tests

echo "App bouwen..."
rm -rf "Mole.app"
mkdir -p "Mole.app/Contents/MacOS" "Mole.app/Contents/Resources"
swiftc -O -target arm64-apple-macos13.0 main.swift MoleLogic.swift \
  -o "Mole.app/Contents/MacOS/Mole" \
  -framework SwiftUI -framework AppKit
cp Info.plist "Mole.app/Contents/Info.plist"

base64 -D icon.png.b64 > /tmp/mole-icon.png
rm -rf /tmp/MoleAppIcon.iconset
mkdir -p /tmp/MoleAppIcon.iconset
for size in 16 32 64 128 256 512; do
  sips -z $size $size /tmp/mole-icon.png --out /tmp/MoleAppIcon.iconset/icon_${size}x${size}.png >/dev/null
  double=$((size * 2))
  sips -z $double $double /tmp/mole-icon.png --out /tmp/MoleAppIcon.iconset/icon_${size}x${size}@2x.png >/dev/null
done
iconutil -c icns /tmp/MoleAppIcon.iconset -o "Mole.app/Contents/Resources/AppIcon.icns"
codesign --force --deep --sign - "Mole.app"

echo "DMG maken..."
rm -rf dmg-src "Mole-1.0.0-macos-arm64.dmg"
mkdir -p dmg-src
cp -R "Mole.app" dmg-src/
ln -s /Applications dmg-src/Applications
hdiutil create -volname "Mole" -srcfolder dmg-src -ov -format UDZO "Mole-1.0.0-macos-arm64.dmg"
echo "Klaar: Mole.app en Mole-1.0.0-macos-arm64.dmg staan in deze map."
