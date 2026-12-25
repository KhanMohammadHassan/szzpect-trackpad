#!/bin/bash
set -euo pipefail

APP_NAME="szzpect trackpad.app"
DEST_APP="/Applications/$APP_NAME"
REPO="KhanMohammadHassan/szzpect-trackpad"
RELEASE_ZIP_URL="https://github.com/$REPO/releases/latest/download/szzpect-trackpad.zip"
TMP_DIR="$(mktemp -d)"

cleanup() {
    rm -rf "$TMP_DIR"
}
trap cleanup EXIT

echo ""
echo "=========================================="
echo "  szzpect trackpad — Easy Installer"
echo "=========================================="
echo ""

if [ "$(uname -s)" != "Darwin" ]; then
    echo "Error: szzpect trackpad is for macOS only."
    exit 1
fi

FROM_SOURCE=0
if [ "${1:-}" = "--from-source" ]; then
    FROM_SOURCE=1
fi

# Close any running instance cleanly before updating
killall SzzpectTrackpad 2>/dev/null || true

install_from_release() {
    echo "[1/3] Downloading latest release from GitHub..."
    if curl -fsSL "$RELEASE_ZIP_URL" -o "$TMP_DIR/szzpect-trackpad.zip"; then
        echo "[2/3] Extracting to /Applications..."
        ditto -x -k "$TMP_DIR/szzpect-trackpad.zip" "$TMP_DIR/extracted"
        if [ -d "$TMP_DIR/extracted/$APP_NAME" ]; then
            rm -rf "$DEST_APP"
            cp -R "$TMP_DIR/extracted/$APP_NAME" "$DEST_APP"
            xattr -dr com.apple.quarantine "$DEST_APP" 2>/dev/null || true
            return 0
        fi
    fi
    return 1
}

install_from_source() {
    echo "[1/3] Checking Xcode Command Line Tools..."
    if ! command -v swift >/dev/null 2>&1; then
        echo "Swift not found. Launching Xcode Command Line Tools installer..."
        xcode-select --install || true
        echo "Please finish installing Command Line Tools, then re-run this script."
        exit 1
    fi

    echo "[2/3] Cloning and building from source..."
    git clone --depth 1 "https://github.com/$REPO.git" "$TMP_DIR/repo"
    cd "$TMP_DIR/repo"
    chmod +x build_app.sh
    ./build_app.sh
    rm -rf "$DEST_APP"
    cp -R "dist/$APP_NAME" "$DEST_APP"
}

if [ "$FROM_SOURCE" -eq 0 ] && install_from_release; then
    echo "Installed pre-built release!"
else
    if [ "$FROM_SOURCE" -eq 0 ]; then
        echo "Pre-built release not available — building from source instead..."
    fi
    install_from_source
fi

echo "[3/3] Refreshing macOS LaunchServices & launching app..."
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$DEST_APP" || true
open "$DEST_APP"

echo ""
echo "Done! szzpect trackpad is installed at:"
echo "  $DEST_APP"
echo ""
echo "Next: A welcome window just opened and will guide you through"
echo "enabling Accessibility permission (takes 1 click)."
echo ""
