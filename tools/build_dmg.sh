#!/bin/bash
# Build a styled drag-to-Applications DMG from a signed FlipSheet.app.
# Usage: ./tools/build_dmg.sh [path/to/FlipSheet.app] [output.dmg]
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
if [ -n "${1:-}" ]; then
  APP="$1"
elif [ -d "$ROOT/build/DerivedData/Build/Products/Release/FlipSheet.app" ]; then
  APP="$ROOT/build/DerivedData/Build/Products/Release/FlipSheet.app"
else
  APP="/Applications/FlipSheet.app"
fi
VERSION="$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$APP/Contents/Info.plist")"
DMG="${2:-$ROOT/dist/FlipSheet-$VERSION.dmg}"
BACKGROUND="$ROOT/tools/dmg-background.tiff"
VOLNAME="FlipSheet $VERSION"

test -d "$APP" || { echo "Missing app: $APP" >&2; exit 1; }
test -f "$BACKGROUND" || { echo "Missing DMG background: $BACKGROUND" >&2; exit 1; }
/usr/bin/codesign --verify --deep --strict "$APP"
mkdir -p "$(dirname "$DMG")"

WORK="$(mktemp -d "${TMPDIR:-/tmp}/flipsheet-dmg.XXXXXX")"
STAGE="$WORK/stage"
RW="$WORK/FlipSheet-$VERSION-rw.dmg"
MOUNT=""
cleanup() {
  if [ -n "$MOUNT" ] && [ -d "$MOUNT" ]; then
    /usr/bin/hdiutil detach "$MOUNT" -force >/dev/null 2>&1 || true
  fi
  /bin/rm -rf "$WORK"
}
trap cleanup EXIT

# Stage: app + Applications shortcut + hidden background. README goes in a hidden .docs folder.
mkdir -p "$STAGE/FlipSheet/.background" "$STAGE/FlipSheet/.docs"
/usr/bin/ditto "$APP" "$STAGE/FlipSheet/FlipSheet.app"
/bin/ln -s /Applications "$STAGE/FlipSheet/Applications"
/bin/cp "$BACKGROUND" "$STAGE/FlipSheet/.background/background.tiff"
/bin/cp "$ROOT/README.md" "$STAGE/FlipSheet/.docs/README.md"

/usr/bin/hdiutil create -volname "$VOLNAME" -srcfolder "$STAGE/FlipSheet" -ov -format UDRW "$RW" >/dev/null
ATTACH_OUTPUT="$(/usr/bin/hdiutil attach -readwrite -noverify -noautoopen "$RW")"
MOUNT="$(printf "%s\n" "$ATTACH_OUTPUT" | /usr/bin/awk '/\/Volumes\// { sub(/^.*\/Volumes\//,"/Volumes/"); print; exit }')"
test -d "$MOUNT" || { echo "Could not mount staging volume" >&2; exit 1; }
sleep 1

# Apply the Finder layout. The window and icons are scaled for the 667×417 backdrop.
/usr/bin/osascript <<APPLESCRIPT
tell application "Finder"
  tell disk "$VOLNAME"
    open
    delay 0.4
    set current view of container window to icon view
    set toolbar visible of container window to false
    set statusbar visible of container window to false
    set bounds of container window to {402, 257, 1069, 699}
    set opts to the icon view options of container window
    set arrangement of opts to not arranged
    set icon size of opts to 85
    set text size of opts to 12
    set background picture of opts to POSIX file "$MOUNT/.background/background.tiff"
    set position of item "FlipSheet.app" of container window to {112, 250}
    set position of item "Applications" of container window to {555, 250}
    update without registering applications
    delay 1.2
    close
  end tell
end tell
APPLESCRIPT

/bin/sync
for attempt in 1 2 3 4 5; do
  if /usr/bin/hdiutil detach "$MOUNT" >/dev/null 2>&1; then
    MOUNT=""
    break
  fi
  sleep 1
done
if [ -n "$MOUNT" ]; then
  echo "Could not detach staging volume: $MOUNT" >&2
  exit 1
fi

/usr/bin/hdiutil convert "$RW" -format UDZO -ov -o "$DMG" >/dev/null
/usr/bin/codesign --force --sign - "$DMG"
/usr/bin/hdiutil verify "$DMG" >/dev/null
/usr/bin/shasum -a 256 "$DMG" | /usr/bin/awk -v f="$(basename "$DMG")" '{print $1 "  " f}' > "$DMG.sha256"
echo "DMG: $DMG"
echo "SHA256: $(/usr/bin/awk '{print $1}' "$DMG.sha256")"
