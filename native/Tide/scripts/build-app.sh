#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
REPO_ROOT="$(cd "$PROJECT_DIR/../.." && pwd)"
APP_NAME="Tide"
BUILD_DIR="$PROJECT_DIR/.build/release"
OUT_DIR="$PROJECT_DIR/build"
APP_BUNDLE="$OUT_DIR/$APP_NAME.app"

echo "Building $APP_NAME (Swift release, arm64)..."
cd "$PROJECT_DIR"
swift build -c release --arch arm64

echo "Assembling $APP_BUNDLE..."
rm -rf "$APP_BUNDLE"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources/icons"

cp "$BUILD_DIR/$APP_NAME" "$APP_BUNDLE/Contents/MacOS/$APP_NAME"
chmod +x "$APP_BUNDLE/Contents/MacOS/$APP_NAME"

if [[ -f "$REPO_ROOT/assets/icon.icns" ]]; then
  cp "$REPO_ROOT/assets/icon.icns" "$APP_BUNDLE/Contents/Resources/icon.icns"
fi
if [[ -d "$REPO_ROOT/assets/icons" ]]; then
  cp -R "$REPO_ROOT/assets/icons/"* "$APP_BUNDLE/Contents/Resources/icons/" 2>/dev/null || true
fi

cat > "$APP_BUNDLE/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>CFBundleDevelopmentRegion</key>
  <string>en</string>
  <key>CFBundleExecutable</key>
  <string>Tide</string>
  <key>CFBundleIconFile</key>
  <string>icon.icns</string>
  <key>CFBundleIdentifier</key>
  <string>com.jeffli.tide</string>
  <key>CFBundleInfoDictionaryVersion</key>
  <string>6.0</string>
  <key>CFBundleName</key>
  <string>Tide</string>
  <key>CFBundleDisplayName</key>
  <string>Tide</string>
  <key>CFBundlePackageType</key>
  <string>APPL</string>
  <key>CFBundleShortVersionString</key>
  <string>2.0.0</string>
  <key>CFBundleVersion</key>
  <string>2.0.0</string>
  <key>LSMinimumSystemVersion</key>
  <string>13.0</string>
  <key>LSUIElement</key>
  <true/>
  <key>NSHighResolutionCapable</key>
  <true/>
  <key>CFBundleURLTypes</key>
  <array>
    <dict>
      <key>CFBundleURLName</key>
      <string>Web links</string>
      <key>CFBundleURLSchemes</key>
      <array>
        <string>http</string>
        <string>https</string>
      </array>
    </dict>
  </array>
</dict>
</plist>
PLIST

codesign --force --deep --sign - "$APP_BUNDLE"
xattr -cr "$APP_BUNDLE"

echo "Done! Bundle size:"
du -sh "$APP_BUNDLE"
du -sh "$APP_BUNDLE/Contents/"*
