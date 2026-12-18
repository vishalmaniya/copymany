#!/bin/bash
# Builds a universal, signed and notarized build/CopyMany.zip that opens without a warning.
# It doesn't publish anything. Setup: docs/RELEASING.md
set -euo pipefail
cd "$(dirname "$0")/.."

: "${SIGN_IDENTITY:?Set SIGN_IDENTITY to your \"Developer ID Application: …\" certificate. See docs/RELEASING.md}"
PROFILE="${NOTARY_PROFILE:-copymany}"
APP="build/CopyMany.app"
ZIP="build/CopyMany.zip"

make test
UNIVERSAL=1 SIGN_IDENTITY="$SIGN_IDENTITY" ./scripts/build-app.sh

echo "› Sending to Apple for notarization…"
rm -f "$ZIP"
ditto -c -k --keepParent "$APP" "$ZIP"
xcrun notarytool submit "$ZIP" --keychain-profile "$PROFILE" --wait
xcrun stapler staple "$APP"

# Zip again so the download contains the stapled ticket.
rm -f "$ZIP"
ditto -c -k --keepParent "$APP" "$ZIP"

echo "› Checking it the way a new Mac would…"
spctl --assess --type execute --verbose "$APP"

VERSION="$(/usr/libexec/PlistBuddy -c 'Print CFBundleShortVersionString' Resources/Info.plist)"
SHA="$(shasum -a 256 "$ZIP" | cut -d' ' -f1)"
cat <<DONE

✓ $ZIP is ready.
  Version  $VERSION
  SHA-256  $SHA

Publish it with:
  gh release create v$VERSION $ZIP --title "CopyMany $VERSION" --notes-file docs/release-notes/$VERSION.md
DONE
