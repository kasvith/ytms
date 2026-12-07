#!/bin/bash
#
# Builds a release ytms.app bundle (Dock identity, bundle id com.kasvith.ytms) into dist/.
# Usage: scripts/package.sh [--debug] [--open]
#   --debug  a debug build instead, with the dev harness MCP server on 127.0.0.1:47811 (see .mcp.json)
#
set -euo pipefail
cd "$(dirname "$0")/.."

APP_NAME="ytms"
DIST="dist"
APP="$DIST/$APP_NAME.app"

CONFIG=release
OPEN=false
for arg in "$@"; do
    case "$arg" in
        --debug) CONFIG=debug ;;
        --open) OPEN=true ;;
        *) echo "unknown option $arg" >&2; exit 1 ;;
    esac
done

echo "▸ Building ${CONFIG}…"
swift build -c "$CONFIG"
RELEASE_DIR="$(swift build -c "$CONFIG" --show-bin-path)"

echo "▸ Assembling $APP_NAME.app…"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

cp "$RELEASE_DIR/$APP_NAME" "$APP/Contents/MacOS/$APP_NAME"
cp "Packaging/Info.plist"   "$APP/Contents/Info.plist"
# The icon: "Two into one", from its 1024 px master (the art keeps the macOS grid's transparent margin).
# ponytail: one look only; dark, clear and tinted need an Icon Composer .icon compiled by actool.
ICON="Assets/AppIcon/ytms-icon-1024.png"
if [ -f "$ICON" ]; then
    ICONSET="$(mktemp -d)/AppIcon.iconset"
    mkdir -p "$ICONSET"
    for size in 16 32 128 256 512; do
        sips -z "$size" "$size" "$ICON" --out "$ICONSET/icon_${size}x${size}.png" >/dev/null
        sips -z $((size * 2)) $((size * 2)) "$ICON" --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null
    done
    iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
    /usr/libexec/PlistBuddy -c "Add :CFBundleIconFile string AppIcon" "$APP/Contents/Info.plist"
fi
printf 'APPL????' > "$APP/Contents/PkgInfo"

# SwiftPM resource bundles (YTMKit's challenge solver JS, etc.) go in Contents/Resources, the signed
# app-bundle resource area.
for bundle in "$RELEASE_DIR"/*.bundle; do
    [ -e "$bundle" ] || continue
    [[ "$bundle" == *Tests.bundle ]] && continue   # test fixtures, there when tests were built alongside
    cp -R "$bundle" "$APP/Contents/Resources/"
done
# The app looks for them there (ChallengeSolver.resources); without them it can't play.
[ -d "$APP/Contents/Resources/ytms_YTMKit.bundle" ] || { echo "YTMKit's resources are missing" >&2; exit 1; }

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

# The Keychain ties the saved session to the signing team: an Apple Development certificate (free
# with an Apple ID, made in Xcode › Settings › Accounts) keeps it the same app from build to build,
# so it stops asking after every rebuild. Without a team, it's tied to the exact build. Failing that,
# a self-signed "ytms Development" identity; then ad hoc (CI, a fresh Mac). YTMS_SIGN_IDENTITY overrides.
APPLE_DEV="$(security find-identity -v -p codesigning 2>/dev/null | awk -F'"' '/Apple Development/ {print $2; exit}')"
IDENTITY="${YTMS_SIGN_IDENTITY:-${APPLE_DEV:-ytms Development}}"
if security find-certificate -c "$IDENTITY" >/dev/null 2>&1; then
    echo "▸ Code signing (${IDENTITY})…"
    codesign --force --sign "$IDENTITY" "$APP"
else
    echo "▸ Code signing (ad-hoc)…"
    codesign --force --sign - "$APP"
fi

echo "▸ Verifying signature…"
codesign --verify --strict "$APP"

echo "✓ Built $APP"
codesign -dv "$APP" 2>&1 | sed 's/^/    /' || true

if $OPEN; then
    echo "▸ Launching…"
    open "$APP"
fi
