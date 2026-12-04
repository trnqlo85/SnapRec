#!/usr/bin/env bash
set -euo pipefail

VERSION="${1:-1.0.0}"
APP_PATH="${2:-/Applications/SnapRec.app}"
ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
OUT_DMG="$ROOT_DIR/SnapRec-v${VERSION}-macOS.dmg"

if [ ! -d "$APP_PATH" ]; then
  echo "App not found at $APP_PATH" >&2
  exit 1
fi

STAGE_DIR="$(mktemp -d)"
trap 'rm -rf "$STAGE_DIR"' EXIT

ditto "$APP_PATH" "$STAGE_DIR/SnapRec.app"
ln -s /Applications "$STAGE_DIR/Applications"

rm -f "$OUT_DMG"
hdiutil create -volname "SnapRec" -srcfolder "$STAGE_DIR" -ov -format UDZO "$OUT_DMG" >/dev/null

SHA256="$(shasum -a 256 "$OUT_DMG" | awk '{print $1}')"
echo "DMG: $OUT_DMG"
echo "SHA256: $SHA256"
