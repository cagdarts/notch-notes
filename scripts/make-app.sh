#!/bin/zsh
# Builds build/Notch Notes.app from the SPM release binary. No Xcode required.
#   UNIVERSAL=1                          build arm64 + x86_64 (for releases)
#   SIGN_IDENTITY="Developer ID ..."     sign with hardened runtime (notarizable); ad-hoc otherwise
set -euo pipefail
cd "$(dirname "$0")/.."

APP_NAME="Notch Notes"
BUNDLE_ID="app.notchnotes.NotchNotes"
VERSION="1.0.1"
BUILD_NUMBER="2"

if [[ -n "${UNIVERSAL:-}" ]]; then
    swift build -c release --arch arm64 --arch x86_64
    BIN=".build/apple/Products/Release/NotchNotes"
else
    swift build -c release
    BIN="$(swift build -c release --show-bin-path)/NotchNotes"
fi

APP="build/$APP_NAME.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/NotchNotes"
# Icon: regenerate with `swift scripts/make-icon.swift .` after changing the drawing.
[[ -f Resources/AppIcon.icns ]] || swift scripts/make-icon.swift .
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"

cat > "$APP/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key><string>$APP_NAME</string>
    <key>CFBundleDisplayName</key><string>$APP_NAME</string>
    <key>CFBundleIdentifier</key><string>$BUNDLE_ID</string>
    <key>CFBundleExecutable</key><string>NotchNotes</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundleShortVersionString</key><string>$VERSION</string>
    <key>CFBundleVersion</key><string>$BUILD_NUMBER</string>
    <key>LSMinimumSystemVersion</key><string>14.0</string>
    <key>LSApplicationCategoryType</key><string>public.app-category.productivity</string>
    <key>NSHumanReadableCopyright</key><string>© 2026 Çağdaş Ağırtaş. MIT License.</string>
    <!-- Menu bar style app: no Dock icon, no app menu. -->
    <key>LSUIElement</key><true/>
    <key>NSHighResolutionCapable</key><true/>
</dict>
</plist>
PLIST

# Hardened runtime (--options runtime) is required for notarization. No entitlements needed.
if [[ -n "${SIGN_IDENTITY:-}" ]]; then
    codesign --force --options runtime --timestamp --sign "$SIGN_IDENTITY" "$APP"
else
    codesign --force --sign - "$APP"
fi
echo "Architectures: $(lipo -archs "$APP/Contents/MacOS/NotchNotes")"
echo "Built $APP"
