#!/bin/bash
# Builds build/CopyMany.app from the Swift package.
#   SIGN_IDENTITY  code-signing identity; ad-hoc signing is the default
#   UNIVERSAL=1    build for Apple silicon and Intel (default: this Mac only)
set -euo pipefail
cd "$(dirname "$0")/.."

APP="build/CopyMany.app"
ICON="Resources/AppIcon.icns"
IDENTITY="${SIGN_IDENTITY:--}"

[ -f "$ICON" ] || ./scripts/make-icon.sh

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

if [ "${UNIVERSAL:-0}" = 1 ]; then
  BINARIES=()
  for arch in arm64 x86_64; do
    echo "› Compiling for ${arch}…"
    swift build -c release --product CopyMany --triple "${arch}-apple-macosx14.0"
    BINARIES+=("$(swift build -c release --triple "${arch}-apple-macosx14.0" --show-bin-path)/CopyMany")
  done
  lipo -create "${BINARIES[@]}" -output "$APP/Contents/MacOS/CopyMany"
else
  echo "› Compiling…"
  swift build -c release --product CopyMany
  cp "$(swift build -c release --show-bin-path)/CopyMany" "$APP/Contents/MacOS/CopyMany"
fi

cp Resources/Info.plist "$APP/Contents/Info.plist"
cp "$ICON" "$APP/Contents/Resources/AppIcon.icns"

echo "› Signing…"
SIGN_ARGS=(--force --options runtime --identifier io.github.vishalmaniya.copymany --sign "$IDENTITY")
[ "$IDENTITY" = "-" ] || SIGN_ARGS+=(--timestamp)
codesign "${SIGN_ARGS[@]}" "$APP"

echo "✓ Built $APP ($(lipo -archs "$APP/Contents/MacOS/CopyMany"))"
