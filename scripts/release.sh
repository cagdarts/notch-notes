#!/bin/zsh
# Builds a universal, Developer ID signed, notarized and stapled build/NotchNotes.zip for GitHub Releases.
# Needs the Developer ID certificate in the keychain and a notarytool keychain profile
# (create it in your own terminal: xcrun notarytool store-credentials <profile>).
set -euo pipefail
cd "$(dirname "$0")/.."

SIGN_IDENTITY="${SIGN_IDENTITY:-Developer ID Application: Cagdas Agirtas (FDH6MWPL9X)}"
NOTARY_PROFILE="${NOTARY_PROFILE:-prog-player-notary}"
APP="build/Notch Notes.app"
ZIP="build/NotchNotes.zip"

UNIVERSAL=1 SIGN_IDENTITY="$SIGN_IDENTITY" ./scripts/make-app.sh

# Notarize a zip of the app, then staple the ticket to the app itself.
rm -f "$ZIP" build/notarize.zip
ditto -c -k --keepParent "$APP" build/notarize.zip
xcrun notarytool submit build/notarize.zip --keychain-profile "$NOTARY_PROFILE" --wait
xcrun stapler staple "$APP"
spctl -a -vvv -t exec "$APP"   # must say: source=Notarized Developer ID

# Ship the stapled app. Always ditto, never zip, so the signature survives.
rm -f build/notarize.zip
ditto -c -k --keepParent "$APP" "$ZIP"
# Keep only the zip, so Spotlight does not list a second copy of the app.
rm -rf "$APP"
echo "Release: $ZIP ($(du -h "$ZIP" | cut -f1))"
