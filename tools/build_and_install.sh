#!/bin/bash
# Build FlipSheet from the Swift sources with Swift Package Manager.
# No .xcodeproj is required. The Apple Swift toolchain and macOS SDK are still needed.
# This does NOT create a distribution package. When you explicitly need one:
#   ./tools/build_dmg.sh build/FlipSheet.app
# Usage: ./tools/build_and_install.sh [--no-install]
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
APP_NAME="FlipSheet"
BUILD_DIR="$ROOT/build"
SCRATCH="$BUILD_DIR/swiftpm"
APP="$BUILD_DIR/$APP_NAME.app"
DEST_DIR="${INSTALL_DIR:-/Applications}"
DEST="$DEST_DIR/$APP_NAME.app"
INSTALL=1
if [ "${1:-}" = "--no-install" ]; then INSTALL=0; fi

cd "$ROOT"
echo "Building $APP_NAME (Release) with Swift Package Manager…"
/usr/bin/xcrun swift build -c release --scratch-path "$SCRATCH"
BIN_DIR="$(/usr/bin/xcrun swift build -c release --scratch-path "$SCRATCH" --show-bin-path)"
RESOURCE_BUNDLE="$(/usr/bin/find "$BIN_DIR" -maxdepth 1 -type d -name "${APP_NAME}_*.bundle" -print -quit)"
test -x "$BIN_DIR/$APP_NAME"
test -d "$RESOURCE_BUNDLE/Contents/Resources"

ICON_WORK="$(/usr/bin/mktemp -d "${TMPDIR:-/tmp}/flipsheet-icon.XXXXXX")"
trap 'rm -rf "$ICON_WORK"' EXIT

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
/bin/cp "$BIN_DIR/$APP_NAME" "$APP/Contents/MacOS/$APP_NAME"
/bin/cp "$ROOT/FlipSheet/Info.plist" "$APP/Contents/Info.plist"
/usr/bin/ditto "$RESOURCE_BUNDLE/Contents/Resources/" "$APP/Contents/Resources/"

# SwiftPM does not compile the AppIcon.icon package. Build the .icns from the checked-in 1024px icon instead.
mkdir -p "$ICON_WORK/AppIcon.iconset"
ICON="$ROOT/assets/app-icon.png"
for spec in "16:icon_16x16.png" "32:icon_16x16@2x.png" "32:icon_32x32.png" "64:icon_32x32@2x.png" "128:icon_128x128.png" "256:icon_128x128@2x.png" "256:icon_256x256.png" "512:icon_256x256@2x.png" "512:icon_512x512.png" "1024:icon_512x512@2x.png"; do
  size="${spec%%:*}"
  name="${spec#*:}"
  /usr/bin/sips -z "$size" "$size" "$ICON" --out "$ICON_WORK/AppIcon.iconset/$name" >/dev/null
done
/usr/bin/iconutil -c icns "$ICON_WORK/AppIcon.iconset" -o "$APP/Contents/Resources/AppIcon.icns"

/usr/bin/codesign --force --deep --sign - "$APP"
/usr/bin/codesign --verify --deep --strict "$APP"

echo "Version: $(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$APP/Contents/Info.plist") (build $(/usr/libexec/PlistBuddy -c "Print :CFBundleVersion" "$APP/Contents/Info.plist"))"
echo "Built: $APP"

if [ "$INSTALL" = 1 ]; then
  mkdir -p "$DEST_DIR"
  rm -rf "$DEST"
  /usr/bin/ditto "$APP" "$DEST"
  /usr/bin/codesign --verify --deep --strict "$DEST"
  echo "Installed: $DEST"
fi

echo "No DMG was created. Run ./tools/build_dmg.sh when you explicitly want to package a release."