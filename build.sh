#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")" && pwd)"
APP_DIR="$ROOT_DIR/SnapRec.app"
CONTENTS_DIR="$APP_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

rm -rf "$APP_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

cp "$ROOT_DIR/Resources/Info.plist" "$CONTENTS_DIR/Info.plist"
cp "$ROOT_DIR/Resources/AppIcon.icns" "$RESOURCES_DIR/AppIcon.icns"

ARCH="$(uname -m)"

swiftc \
  -O \
  -target "${ARCH}-apple-macos15.0" \
  -framework Cocoa \
  -framework Carbon \
  -framework ScreenCaptureKit \
  -framework CoreMedia \
  -framework AVFoundation \
  "$ROOT_DIR/Sources/SnapRec.swift" \
  -o "$MACOS_DIR/SnapRec"

if security find-identity -v -p codesigning | grep -q "SnapRec Local"; then
  codesign --force --deep --sign "SnapRec Local" "$APP_DIR"
else
  codesign --force --deep --sign - "$APP_DIR"
fi

echo "Built $APP_DIR"
