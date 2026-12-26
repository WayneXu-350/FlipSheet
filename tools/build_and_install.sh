#!/bin/bash
# Build FlipSheet with Xcode and optionally install it for local testing.
# This does NOT create a distribution package. When you explicitly need one:
#   ./tools/build_dmg.sh build/DerivedData/Build/Products/Release/FlipSheet.app
# Usage: ./tools/build_and_install.sh [--no-install]
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
PROJECT="$ROOT/FlipSheet.xcodeproj"
SCHEME="FlipSheet"
DERIVED="$ROOT/build/DerivedData"
APP_NAME="FlipSheet"
BUILT="$DERIVED/Build/Products/Release/$APP_NAME.app"
DEST_DIR="${INSTALL_DIR:-/Applications}"
DEST="$DEST_DIR/$APP_NAME.app"
INSTALL=1
if [ "${1:-}" = "--no-install" ]; then INSTALL=0; fi

cd "$ROOT"
echo "Building $SCHEME (Release) with Xcode…"
/usr/bin/xcodebuild -project "$PROJECT" -scheme "$SCHEME" -configuration Release -derivedDataPath "$DERIVED" build
test -d "$BUILT"

/usr/bin/codesign --verify --deep --strict "$BUILT"

echo "Version: $(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$BUILT/Contents/Info.plist") (build $(/usr/libexec/PlistBuddy -c "Print :CFBundleVersion" "$BUILT/Contents/Info.plist"))"
echo "Built: $BUILT"

if [ "$INSTALL" = 1 ]; then
  mkdir -p "$DEST_DIR"
  rm -rf "$DEST"
  /usr/bin/ditto "$BUILT" "$DEST"
  /usr/bin/codesign --verify --deep --strict "$DEST"
  echo "Installed: $DEST"
fi

echo "No DMG was created. Run ./tools/build_dmg.sh when you explicitly want to package a release."
