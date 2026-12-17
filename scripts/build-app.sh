#!/bin/bash
# Builds build/ClipStack.app from the Swift package.
# Set SIGN_IDENTITY to a code-signing identity to sign with it; ad-hoc signing is the default.
set -euo pipefail
cd "$(dirname "$0")/.."

APP="build/ClipStack.app"
ICON="Resources/AppIcon.icns"

if [ ! -f "$ICON" ]; then
  ./scripts/make-icon.sh
fi

echo "› Compiling (release)…"
swift build -c release
BIN="$(swift build -c release --show-bin-path)/ClipStack"

echo "› Assembling ${APP}…"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/ClipStack"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp "$ICON" "$APP/Contents/Resources/AppIcon.icns"

echo "› Signing…"
codesign --force --options runtime --sign "${SIGN_IDENTITY:--}" --identifier dev.clipstack.app "$APP"

echo "✓ Built $APP"
