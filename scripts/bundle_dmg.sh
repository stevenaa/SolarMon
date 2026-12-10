#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_DIR="$ROOT_DIR/build/SolarMon.app"
STAGING_DIR="$ROOT_DIR/build/dmg_staging"
DMG_PATH="$ROOT_DIR/build/SolarMon.dmg"

if [ ! -d "$APP_DIR" ]; then
    "$ROOT_DIR/scripts/bundle_app.sh"
fi

rm -rf "$STAGING_DIR" "$DMG_PATH"
mkdir -p "$STAGING_DIR"

cp -R "$APP_DIR" "$STAGING_DIR/SolarMon.app"
ln -s /Applications "$STAGING_DIR/Applications"

echo "Creating DMG at $DMG_PATH..."
hdiutil create -volname "SolarMon" -srcfolder "$STAGING_DIR" -ov -format UDZO "$DMG_PATH"

rm -rf "$STAGING_DIR"
echo "Created: $DMG_PATH"
