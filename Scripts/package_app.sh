#!/bin/zsh
set -euo pipefail

ROOT="${0:A:h:h}"
APP_NAME="资产脉搏"
WIDGET_NAME="AssetPulseWidget"
DIST_DIR="$ROOT/dist"
APP_DIR="$DIST_DIR/$APP_NAME.app"
CONTENTS="$APP_DIR/Contents"
WIDGET_DIR="$CONTENTS/PlugIns/$WIDGET_NAME.appex"
ICONSET="$ROOT/.build/AppIcon.iconset"
ARM_BINARY="$ROOT/.build/arm64-apple-macosx/release/AssetPulse"
INTEL_BINARY="$ROOT/.build/x86_64-apple-macosx/release/AssetPulse"
ARM_WIDGET_BINARY="$ROOT/.build/arm64-apple-macosx/release/$WIDGET_NAME"
INTEL_WIDGET_BINARY="$ROOT/.build/x86_64-apple-macosx/release/$WIDGET_NAME"

cd "$ROOT"
swift build -c release --arch arm64
swift build -c release --arch x86_64

rm -rf "$APP_DIR" "$ICONSET"
mkdir -p "$CONTENTS/MacOS" "$CONTENTS/Resources" "$WIDGET_DIR/Contents/MacOS" "$ICONSET"

lipo -create "$ARM_BINARY" "$INTEL_BINARY" -output "$CONTENTS/MacOS/AssetPulse"
cp "$ROOT/Resources/Info.plist" "$CONTENTS/Info.plist"
lipo -create "$ARM_WIDGET_BINARY" "$INTEL_WIDGET_BINARY" -output "$WIDGET_DIR/Contents/MacOS/$WIDGET_NAME"
cp "$ROOT/Resources/WidgetInfo.plist" "$WIDGET_DIR/Contents/Info.plist"

swift "$ROOT/Scripts/make_icon.swift" "$ROOT/.build/AppIcon-1024.png"
for spec in \
    "16 icon_16x16.png" \
    "32 icon_16x16@2x.png" \
    "32 icon_32x32.png" \
    "64 icon_32x32@2x.png" \
    "128 icon_128x128.png" \
    "256 icon_128x128@2x.png" \
    "256 icon_256x256.png" \
    "512 icon_256x256@2x.png" \
    "512 icon_512x512.png" \
    "1024 icon_512x512@2x.png"
do
    pixels="${spec%% *}"
    filename="${spec#* }"
    sips -z "$pixels" "$pixels" "$ROOT/.build/AppIcon-1024.png" --out "$ICONSET/$filename" >/dev/null
done
iconutil -c icns "$ICONSET" -o "$CONTENTS/Resources/AppIcon.icns"

codesign \
    --force \
    --sign - \
    --entitlements "$ROOT/Resources/AssetPulseWidget.entitlements" \
    "$WIDGET_DIR" >/dev/null
codesign \
    --force \
    --sign - \
    --entitlements "$ROOT/Resources/AssetPulse.entitlements" \
    "$APP_DIR" >/dev/null
echo "$APP_DIR"
