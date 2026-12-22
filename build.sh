#!/usr/bin/env bash
set -euo pipefail

DIR="$(cd "$(dirname "$0")" && pwd)"
APP_NAME="QuickReminders"
APP_BUNDLE="$DIR/$APP_NAME.app"
ICONSET="$DIR/AppIcon.iconset"

rm -rf "$APP_BUNDLE" "$ICONSET"
mkdir -p "$APP_BUNDLE/Contents/MacOS"
mkdir -p "$APP_BUNDLE/Contents/Resources"
mkdir -p "$ICONSET"

cp "$DIR/Info.plist" "$APP_BUNDLE/Contents/Info.plist"
if [ -d "$DIR/Resources" ]; then
  cp -R "$DIR/Resources/"* "$APP_BUNDLE/Contents/Resources/"
fi

# Generate macOS AppIcon.icns
ICONTMP="$DIR/.icon_tmp"
rm -rf "$ICONTMP"
mkdir -p "$ICONTMP"
swift "$DIR/make_icon.swift" "$ICONTMP"
cp "$ICONTMP/icon_16.png"   "$ICONSET/icon_16x16.png"
cp "$ICONTMP/icon_32.png"   "$ICONSET/icon_16x16@2x.png"
cp "$ICONTMP/icon_32.png"   "$ICONSET/icon_32x32.png"
cp "$ICONTMP/icon_64.png"   "$ICONSET/icon_32x32@2x.png"
cp "$ICONTMP/icon_128.png"  "$ICONSET/icon_128x128.png"
cp "$ICONTMP/icon_256.png"  "$ICONSET/icon_128x128@2x.png"
cp "$ICONTMP/icon_256.png"  "$ICONSET/icon_256x256.png"
cp "$ICONTMP/icon_512.png"  "$ICONSET/icon_256x256@2x.png"
cp "$ICONTMP/icon_512.png"  "$ICONSET/icon_512x512.png"
cp "$ICONTMP/icon_1024.png" "$ICONSET/icon_512x512@2x.png"
iconutil -c icns "$ICONSET" -o "$APP_BUNDLE/Contents/Resources/AppIcon.icns"
rm -rf "$ICONSET" "$ICONTMP"

swiftc \
  -O \
  -parse-as-library \
  -target arm64-apple-macosx14.0 \
  -framework AppKit \
  -framework SwiftUI \
  -framework EventKit \
  -framework Carbon \
  -framework Combine \
  "$DIR/Sources/RemindersManager.swift" \
  "$DIR/Sources/GlobalHotKey.swift" \
  "$DIR/Sources/QuickRemindersView.swift" \
  "$DIR/Sources/AppDelegate.swift" \
  -o "$APP_BUNDLE/Contents/MacOS/$APP_NAME"

codesign --force --deep --sign - "$APP_BUNDLE"

echo "✅ Built $APP_BUNDLE"
