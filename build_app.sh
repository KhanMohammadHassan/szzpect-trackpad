#!/bin/bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_NAME="szzpect trackpad.app"
BUILD_DIR="$SCRIPT_DIR/.build/release"
OUT_APP="$SCRIPT_DIR/dist/$APP_NAME"

echo "Building SzzpectTrackpad (release)..."
cd "$SCRIPT_DIR"
swift build -c release

echo "Assembling app bundle at $OUT_APP..."
rm -rf "$OUT_APP"
mkdir -p "$OUT_APP/Contents/MacOS"
mkdir -p "$OUT_APP/Contents/Resources"

cp "$BUILD_DIR/SzzpectTrackpad" "$OUT_APP/Contents/MacOS/SzzpectTrackpad"
cp "$SCRIPT_DIR/Resources/Info.plist" "$OUT_APP/Contents/Info.plist"
if [ -f "$SCRIPT_DIR/Resources/AppIcon.icns" ]; then
    cp "$SCRIPT_DIR/Resources/AppIcon.icns" "$OUT_APP/Contents/Resources/AppIcon.icns"
fi
chmod +x "$OUT_APP/Contents/MacOS/SzzpectTrackpad"

echo "Ad-hoc signing for Apple Silicon..."
codesign --force --deep --sign - "$OUT_APP"

echo "Done! App built at:"
echo "  $OUT_APP"
