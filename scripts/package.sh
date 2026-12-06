#!/bin/bash
#
# Builds a release ytms.app bundle (Dock identity, bundle id com.kasvith.ytms) into dist/.
# Usage: scripts/package.sh [--open]
#
set -euo pipefail
cd "$(dirname "$0")/.."

APP_NAME="ytms"
DIST="dist"
APP="$DIST/$APP_NAME.app"

echo "▸ Building release…"
swift build -c release
RELEASE_DIR="$(swift build -c release --show-bin-path)"

echo "▸ Assembling $APP_NAME.app…"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

cp "$RELEASE_DIR/$APP_NAME" "$APP/Contents/MacOS/$APP_NAME"
cp "Packaging/Info.plist"   "$APP/Contents/Info.plist"
if [ -f "Assets/AppIcon/ytms.icns" ]; then
    cp "Assets/AppIcon/ytms.icns" "$APP/Contents/Resources/AppIcon.icns"
    /usr/libexec/PlistBuddy -c "Add :CFBundleIconFile string AppIcon" "$APP/Contents/Info.plist"
fi
printf 'APPL????' > "$APP/Contents/PkgInfo"

# SwiftPM resource bundles (YTMKit's challenge solver JS, etc.) go in Contents/Resources, the signed
# app-bundle resource area.
for bundle in "$RELEASE_DIR"/*.bundle; do
    [ -e "$bundle" ] || continue
    cp -R "$bundle" "$APP/Contents/Resources/"
done

# The release workflow passes the tag; local builds default to the latest tag so a dev build
# doesn't look outdated to the update checker. No reachable tag (a shallow CI checkout) → unstamped.
if [ -z "${VERSION:-}" ]; then
    VERSION="$(git describe --tags --abbrev=0 2>/dev/null || true)"
    VERSION="${VERSION#v}"
fi
if [ -n "${VERSION:-}" ]; then
    echo "▸ Stamping version ${VERSION}…"
    /usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString ${VERSION}" "$APP/Contents/Info.plist"
fi

echo "▸ Code signing (ad-hoc)…"
codesign --force --sign - "$APP"

echo "▸ Verifying signature…"
codesign --verify --strict "$APP"

echo "✓ Built $APP"
codesign -dv "$APP" 2>&1 | sed 's/^/    /' || true

if [[ "${1:-}" == "--open" ]]; then
    echo "▸ Launching…"
    open "$APP"
fi
