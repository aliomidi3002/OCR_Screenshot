#!/bin/bash
# Builds "build/OCR Screenshot.app".
#   --install   also puts it in /Applications and starts it
#   --zip       makes a zip for Apple and Intel Macs
set -euo pipefail
cd "$(dirname "$0")/.."
app="build/OCR Screenshot.app"
arch=()
if [ "${1:-}" = "--zip" ]; then arch=(--arch arm64 --arch x86_64); fi
swift build -c release ${arch[@]+"${arch[@]}"}
program="$(swift build -c release ${arch[@]+"${arch[@]}"} --show-bin-path)/OCRScreenshot"
rm -rf build
mkdir -p "$app/Contents/MacOS" "$app/Contents/Resources"
cp "$program" "$app/Contents/MacOS/OCRScreenshot"
swift scripts/icon.swift build/icon.iconset
iconutil -c icns build/icon.iconset -o "$app/Contents/Resources/icon.icns"
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
<key>CFBundleIdentifier</key><string>local.ocr-screenshot</string>
<key>CFBundleName</key><string>OCR Screenshot</string>
<key>CFBundleExecutable</key><string>OCRScreenshot</string>
<key>CFBundleIconFile</key><string>icon</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleShortVersionString</key><string>1.0</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSMinimumSystemVersion</key><string>14.0</string>
<key>LSUIElement</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "$app"
if [ "${1:-}" = "--zip" ]; then ditto -c -k --keepParent "$app" build/OCR-Screenshot-Mac.zip; fi
if [ "${1:-}" = "--install" ]; then
  pkill -x OCRScreenshot || true
  rm -rf "/Applications/OCR Screenshot.app"
  ditto "$app" "/Applications/OCR Screenshot.app"
  open "/Applications/OCR Screenshot.app"
fi
