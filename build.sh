#!/usr/bin/env bash
set -euo pipefail

APP_NAME="HomePulse"
BUNDLE_ID="com.kristjanbackmeyer.HomePulse"
MIN_SYSTEM_VERSION="26.0"
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ARTIFACTS_DIR="$ROOT_DIR/Artifacts"
APP_BUNDLE="$ARTIFACTS_DIR/$APP_NAME.app"
APP_CONTENTS="$APP_BUNDLE/Contents"
APP_MACOS="$APP_CONTENTS/MacOS"
APP_RESOURCES="$APP_CONTENTS/Resources"
INFO_PLIST="$APP_CONTENTS/Info.plist"
DMG_PATH="$ARTIFACTS_DIR/$APP_NAME.dmg"
DMG_STAGE="$ARTIFACTS_DIR/dmg-root"
APP_ICON_SOURCE="$ROOT_DIR/AppIcon.icns"
SYSTEM_APPLICATIONS_DIR="/Applications"
INSTALLED_APP_BUNDLE="$SYSTEM_APPLICATIONS_DIR/$APP_NAME.app"

artifact_url() {
  local target="$1"
  local dir
  dir="$(cd "$(dirname "$target")" && pwd -P)"
  printf 'file://%s/%s\n' "$dir" "$(basename "$target")"
}

install_to_applications() {
  echo
  printf 'Copy %s to %s and replace the existing app? [y/N] ' "$APP_NAME.app" "$SYSTEM_APPLICATIONS_DIR"

  local reply
  read -r reply

  case "$reply" in
    [Yy]|[Yy][Ee][Ss])
      mkdir -p "$SYSTEM_APPLICATIONS_DIR"
      rm -rf "$INSTALLED_APP_BUNDLE"
      /usr/bin/ditto "$APP_BUNDLE" "$INSTALLED_APP_BUNDLE"
      echo "Installed app bundle:"
      artifact_url "$INSTALLED_APP_BUNDLE"
      echo
      printf 'Run the installed app now? [y/N] '
      read -r reply

      case "$reply" in
        [Yy]|[Yy][Ee][Ss])
          /usr/bin/open -n "$INSTALLED_APP_BUNDLE"
          ;;
        *)
          echo "Skipped launching $INSTALLED_APP_BUNDLE."
          ;;
      esac
      ;;
    *)
      echo "Skipped copying to $SYSTEM_APPLICATIONS_DIR."
      ;;
  esac
}

echo "Preparing Artifacts directory..."
rm -rf "$ARTIFACTS_DIR"
mkdir -p "$APP_MACOS" "$APP_RESOURCES" "$DMG_STAGE"

echo "Building release binary..."
swift build -c release --product "$APP_NAME"
BUILD_BINARY="$(swift build -c release --show-bin-path)/$APP_NAME"

echo "Staging app bundle..."
cp "$BUILD_BINARY" "$APP_MACOS/$APP_NAME"
chmod +x "$APP_MACOS/$APP_NAME"
cp "$APP_ICON_SOURCE" "$APP_RESOURCES/AppIcon.icns"

cat >"$INFO_PLIST" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>en</string>
  <key>CFBundleExecutable</key>
  <string>$APP_NAME</string>
  <key>CFBundleIdentifier</key>
  <string>$BUNDLE_ID</string>
  <key>CFBundleIconFile</key>
  <string>AppIcon</string>
  <key>CFBundleName</key>
  <string>$APP_NAME</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>1.0</string>
  <key>CFBundleVersion</key>
  <string>1</string>
  <key>LSMinimumSystemVersion</key>
  <string>$MIN_SYSTEM_VERSION</string>
  <key>NSHighResolutionCapable</key>
  <true/>
  <key>NSPrincipalClass</key>
  <string>NSApplication</string>
</dict>
</plist>
PLIST

/usr/bin/codesign --force --deep --sign - "$APP_BUNDLE"

echo "Preparing DMG contents..."
cp -R "$APP_BUNDLE" "$DMG_STAGE/"
ln -s /Applications "$DMG_STAGE/Applications"

echo "Creating DMG..."
/usr/bin/hdiutil create \
  -volname "$APP_NAME" \
  -srcfolder "$DMG_STAGE" \
  -ov \
  -format UDZO \
  "$DMG_PATH" >/dev/null

rm -rf "$DMG_STAGE"

echo
echo "Artifacts created:"
artifact_url "$APP_BUNDLE"
artifact_url "$DMG_PATH"

if [[ -t 0 ]]; then
  install_to_applications
else
  echo
  echo "Skipping install prompt because the script is not running interactively."
fi
