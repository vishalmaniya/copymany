#!/bin/bash
# Renders the app icon and packs it into Resources/AppIcon.icns.
set -euo pipefail
cd "$(dirname "$0")/.."

WORK="build/icon"
SET="$WORK/AppIcon.iconset"
rm -rf "$WORK"
mkdir -p "$SET"

swift scripts/make-icon.swift "$WORK/icon_1024.png"

for size in 16 32 128 256 512; do
  sips -z $size $size "$WORK/icon_1024.png" --out "$SET/icon_${size}x${size}.png" >/dev/null
  double=$((size * 2))
  sips -z $double $double "$WORK/icon_1024.png" --out "$SET/icon_${size}x${size}@2x.png" >/dev/null
done

iconutil -c icns "$SET" -o Resources/AppIcon.icns
echo "✓ Resources/AppIcon.icns"
