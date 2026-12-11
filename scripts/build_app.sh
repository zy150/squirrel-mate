#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

APP_NAME="SquirrelMate"
DISPLAY_NAME="鼠须管伴侣"
BUNDLE_ID="io.github.rowanz.squirrel-mate"
VERSION="1.0.0"

DIST_DIR="$ROOT_DIR/dist"
APP_BUNDLE="$DIST_DIR/${APP_NAME}.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

CUSTOM_ICON_PNG=""
BUILD_DMG=false
while [[ $# -gt 0 ]]; do
    case "$1" in
        --icon)
            CUSTOM_ICON_PNG="${2:-}"
            shift 2
            ;;
        --dmg)
            BUILD_DMG=true
            shift
            ;;
        *)
            shift
            ;;
    esac
done
if [[ -z "$CUSTOM_ICON_PNG" && -f "$ROOT_DIR/assets/AppIcon.png" ]]; then
    CUSTOM_ICON_PNG="$ROOT_DIR/assets/AppIcon.png"
fi

echo "==> [1/4] Building ${APP_NAME} (Release configuration)..."
swift build -c release

BIN_PATH="$(swift build -c release --show-bin-path)/${APP_NAME}"
if [[ ! -f "$BIN_PATH" ]]; then
    echo "Error: compiled binary not found at $BIN_PATH" >&2
    exit 1
fi

echo "==> [2/4] Generating macOS high-DPI AppIcon.icns..."
TEMP_ICON_DIR="$(mktemp -d)"
trap 'rm -rf "$TEMP_ICON_DIR"' EXIT
ICONSET_DIR="$TEMP_ICON_DIR/AppIcon.iconset"
mkdir -p "$ICONSET_DIR"

if [[ -n "$CUSTOM_ICON_PNG" && -f "$CUSTOM_ICON_PNG" ]]; then
    echo "    Using custom icon PNG: $CUSTOM_ICON_PNG"
    for sz in 16 32 128 256 512; do
        sips -z "$sz" "$sz" "$CUSTOM_ICON_PNG" --out "$ICONSET_DIR/icon_${sz}x${sz}.png" >/dev/null
        sz2=$((sz * 2))
        sips -z "$sz2" "$sz2" "$CUSTOM_ICON_PNG" --out "$ICONSET_DIR/icon_${sz}x${sz}@2x.png" >/dev/null
    done
else
    swift "$ROOT_DIR/scripts/generate_icon.swift" "$ICONSET_DIR"
fi

rm -rf "$APP_BUNDLE"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

/usr/bin/iconutil -c icns "$ICONSET_DIR" -o "$RESOURCES_DIR/AppIcon.icns"

echo "==> [3/4] Assembling ${APP_NAME}.app bundle..."
cp "$BIN_PATH" "$MACOS_DIR/${APP_NAME}"
chmod +x "$MACOS_DIR/${APP_NAME}"

cat > "$CONTENTS_DIR/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>zh_CN</string>
    <key>CFBundleDisplayName</key>
    <string>${DISPLAY_NAME}</string>
    <key>CFBundleExecutable</key>
    <string>${APP_NAME}</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>${DISPLAY_NAME}</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>${VERSION}</string>
    <key>CFBundleVersion</key>
    <string>1</string>
    <key>LSApplicationCategoryType</key>
    <string>public.app-category.utilities</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSPrincipalClass</key>
    <string>NSApplication</string>
    <key>NSHumanReadableCopyright</key>
    <string>Copyright © 2026 SquirrelMate Contributors. MIT License.</string>
</dict>
</plist>
EOF

echo -n "APPL????" > "$CONTENTS_DIR/PkgInfo"

echo "==> [4/4] Ad-hoc code signing ${APP_BUNDLE}..."
codesign --force --deep --sign - "$APP_BUNDLE"

if [[ "$BUILD_DMG" == "true" ]]; then
    DMG_PATH="$DIST_DIR/${APP_NAME}-${VERSION}.dmg"
    DMG_STAGE="$TEMP_ICON_DIR/dmg_stage"
    mkdir -p "$DMG_STAGE"
    cp -R "$APP_BUNDLE" "$DMG_STAGE/"
    ln -s /Applications "$DMG_STAGE/Applications"
    rm -f "$DMG_PATH"
    echo "==> Packaging DMG: $DMG_PATH..."
    hdiutil create -volname "${DISPLAY_NAME}" -srcfolder "$DMG_STAGE" -ov -format UDZO "$DMG_PATH" >/dev/null
    echo "✅ Successfully packaged DMG: $DMG_PATH"
fi

echo ""
echo "✅ Successfully packaged: $APP_BUNDLE"
echo "   Launch with: open \"$APP_BUNDLE\""
