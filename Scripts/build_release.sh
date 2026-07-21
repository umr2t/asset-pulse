#!/bin/zsh
set -euo pipefail

ROOT="${0:A:h:h}"
APP_NAME="资产脉搏"
VERSION="1.4.0"
APP_DIR="$ROOT/dist/$APP_NAME.app"
RELEASE_DIR="$ROOT/dist/release"
STAGING_DIR="$ROOT/.build/dmg-staging"
DMG_PATH="$RELEASE_DIR/AssetPulse-macOS-$VERSION.dmg"
ZIP_PATH="$RELEASE_DIR/AssetPulse-macOS-$VERSION.zip"

"$ROOT/Scripts/package_app.sh"

rm -rf "$RELEASE_DIR" "$STAGING_DIR"
mkdir -p "$RELEASE_DIR" "$STAGING_DIR"

ditto "$APP_DIR" "$STAGING_DIR/$APP_NAME.app"
cp "$ROOT/Resources/安装说明.txt" "$STAGING_DIR/安装说明.txt"
ln -s /Applications "$STAGING_DIR/Applications"

hdiutil create \
    -volname "$APP_NAME $VERSION" \
    -srcfolder "$STAGING_DIR" \
    -ov \
    -format UDZO \
    "$DMG_PATH" >/dev/null

ditto -c -k --sequesterRsrc --keepParent "$APP_DIR" "$ZIP_PATH"

cd "$RELEASE_DIR"
shasum -a 256 "${DMG_PATH:t}" "${ZIP_PATH:t}" > SHA256.txt

echo "$DMG_PATH"
echo "$ZIP_PATH"
