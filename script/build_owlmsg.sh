#!/usr/bin/env bash
# Build OWLMsg.app, sign it, and install it to /Applications.
# Usage: ./script/build_owlmsg.sh [--no-install] [--open]
set -euo pipefail

APP_NAME="OWLMsg"
BUNDLE_ID="com.owlmsg.app"
MIN_SYS="14.0"
VERSION="0.1.1"

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
DIST="$ROOT/dist"
APP="$DIST/$APP_NAME.app"
CONTENTS="$APP/Contents"
MACOS="$CONTENTS/MacOS"
RES="$CONTENTS/Resources"
ICONSET="$DIST/$APP_NAME.iconset"
ICNS="$RES/AppIcon.icns"

INSTALL=1
OPEN=0
ZIP=0
ARCH_FLAGS=""
for arg in "$@"; do
  case "$arg" in
    --no-install) INSTALL=0 ;;
    --open) OPEN=1 ;;
    --zip) ZIP=1 ;;                                       # produce a release .zip
    --universal) ARCH_FLAGS="--arch arm64 --arch x86_64" ;; # Intel + Apple Silicon
  esac
done

# Prefer a real Apple Development identity (better for notifications); fall back to ad-hoc.
SIGN="${OWLMSG_SIGNING_IDENTITY:-}"
if [[ -z "$SIGN" ]]; then
  SIGN="$(security find-identity -v -p codesigning 2>/dev/null | awk '/"Apple Development:/ {print $2}' | head -1)"
fi
[[ -z "$SIGN" ]] && SIGN="-"

echo "==> swift build -c release $ARCH_FLAGS"
swift build -c release $ARCH_FLAGS
BIN="$(swift build -c release $ARCH_FLAGS --show-bin-path)/$APP_NAME"

echo "==> generating icon"
rm -rf "$ICONSET"
swift "$ROOT/script/generate_app_icon.swift" "$ICONSET"

echo "==> assembling $APP"
pkill -x "$APP_NAME" 2>/dev/null || true
rm -rf "$APP"
mkdir -p "$MACOS" "$RES"
cp "$BIN" "$MACOS/$APP_NAME"
chmod +x "$MACOS/$APP_NAME"
iconutil -c icns "$ICONSET" -o "$ICNS"

cat > "$CONTENTS/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleName</key><string>$APP_NAME</string>
  <key>CFBundleDisplayName</key><string>$APP_NAME</string>
  <key>CFBundleExecutable</key><string>$APP_NAME</string>
  <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
  <key>CFBundleIconFile</key><string>AppIcon</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>CFBundleShortVersionString</key><string>$VERSION</string>
  <key>CFBundleVersion</key><string>2</string>
  <key>CFBundleInfoDictionaryVersion</key><string>6.0</string>
  <key>CFBundleDevelopmentRegion</key><string>en</string>
  <key>LSMinimumSystemVersion</key><string>$MIN_SYS</string>
  <key>LSApplicationCategoryType</key><string>public.app-category.social-networking</string>
  <key>NSHighResolutionCapable</key><true/>
  <key>NSPrincipalClass</key><string>NSApplication</string>
  <key>NSCameraUsageDescription</key><string>OWLMsg needs the camera for Messenger video calls.</string>
  <key>NSMicrophoneUsageDescription</key><string>OWLMsg needs the microphone for Messenger voice and video calls.</string>
</dict>
</plist>
PLIST

echo "==> codesigning ($SIGN)"
codesign --force --deep --sign "$SIGN" "$APP" >/dev/null

if [[ "$ZIP" -eq 1 ]]; then
  ZIP_PATH="$DIST/$APP_NAME-$VERSION.zip"
  echo "==> packaging release zip -> $ZIP_PATH"
  rm -f "$ZIP_PATH"
  ditto -c -k --keepParent "$APP" "$ZIP_PATH"
  echo "Release zip: $ZIP_PATH"
fi

if [[ "$INSTALL" -eq 1 ]]; then
  DEST="/Applications/$APP_NAME.app"
  echo "==> installing to $DEST"
  pkill -x "$APP_NAME" 2>/dev/null || true
  rm -rf "$DEST"
  if cp -R "$APP" "$DEST" 2>/dev/null; then
    echo "Installed: $DEST"
  else
    echo "!! Could not write to /Applications (permission). Run:"
    echo "   sudo cp -R \"$APP\" \"$DEST\""
  fi
fi

if [[ "$OPEN" -eq 1 ]]; then
  open "/Applications/$APP_NAME.app" 2>/dev/null || open "$APP"
fi

echo "==> done"
