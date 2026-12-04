#!/bin/zsh
# Builds a release "Notch Notes.app" for this Mac and installs it to ~/Applications.
set -euo pipefail
cd "$(dirname "$0")/.."

APP="build/Notch Notes.app"
DEST="$HOME/Applications"

./scripts/make-app.sh

mkdir -p "$DEST"
rm -rf "$DEST/Notch Notes.app"
cp -R "$APP" "$DEST/"
# Drop the staging copy so Spotlight lists only the installed app.
rm -rf "$APP"
# Refresh Finder / Login Items icon cache for the new bundle.
touch "$DEST/Notch Notes.app"
echo "Installed: $DEST/Notch Notes.app"
