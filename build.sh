#!/bin/bash
set -euo pipefail

DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
cd "$DIR"

APP_NAME="InterviewCopilot"
VERSION="${VERSION:-2.0.0}"
BUILD_DIR="$DIR/build"
APP_BUNDLE="$BUILD_DIR/${APP_NAME}.app"
CONTENTS_DIR="$APP_BUNDLE/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

MAKE_DMG=false
DO_INSTALL=false

for arg in "$@"; do
    case "$arg" in
        --dmg) MAKE_DMG=true ;;
        --install) DO_INSTALL=true ;;
        *)
            echo "Unknown option: $arg"
            echo "Usage: ./build.sh [--dmg] [--install]"
            exit 1
            ;;
    esac
done

echo "▶ Building $APP_NAME v${VERSION} (macOS Native Swift / arm64)..."
rm -rf "$BUILD_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR"

SWIFT_FILES=()
while IFS= read -r file; do
    SWIFT_FILES+=("$file")
done < <(find "$DIR/Sources" -name '*.swift' | sort)

echo "▶ Compiling ${#SWIFT_FILES[@]} Swift source files..."
swiftc \
    -target arm64-apple-macosx14.2 \
    -O \
    -swift-version 5 \
    "${SWIFT_FILES[@]}" \
    -o "$MACOS_DIR/$APP_NAME" \
    -framework AppKit \
    -framework SwiftUI \
    -framework AVFoundation \
    -framework CoreAudio \
    -framework AudioToolbox \
    -framework Speech \
    -framework PDFKit \
    -framework Security \
    -framework Carbon \
    -lz

cp "$DIR/Info.plist" "$CONTENTS_DIR/Info.plist"

# Generate AppIcon.icns from docs/logo.png if available
if [ -f "$DIR/docs/logo.png" ] && command -v sips >/dev/null 2>&1 && command -v iconutil >/dev/null 2>&1; then
    echo "▶ Generating AppIcon.icns from docs/logo.png..."
    ICONSET="$BUILD_DIR/AppIcon.iconset"
    mkdir -p "$ICONSET"
    sips -z 16 16     "$DIR/docs/logo.png" --out "$ICONSET/icon_16x16.png" >/dev/null 2>&1
    sips -z 32 32     "$DIR/docs/logo.png" --out "$ICONSET/icon_16x16@2x.png" >/dev/null 2>&1
    sips -z 32 32     "$DIR/docs/logo.png" --out "$ICONSET/icon_32x32.png" >/dev/null 2>&1
    sips -z 64 64     "$DIR/docs/logo.png" --out "$ICONSET/icon_32x32@2x.png" >/dev/null 2>&1
    sips -z 128 128   "$DIR/docs/logo.png" --out "$ICONSET/icon_128x128.png" >/dev/null 2>&1
    sips -z 256 256   "$DIR/docs/logo.png" --out "$ICONSET/icon_128x128@2x.png" >/dev/null 2>&1
    sips -z 256 256   "$DIR/docs/logo.png" --out "$ICONSET/icon_256x256.png" >/dev/null 2>&1
    sips -z 512 512   "$DIR/docs/logo.png" --out "$ICONSET/icon_256x256@2x.png" >/dev/null 2>&1
    sips -z 512 512   "$DIR/docs/logo.png" --out "$ICONSET/icon_512x512.png" >/dev/null 2>&1
    sips -z 1024 1024 "$DIR/docs/logo.png" --out "$ICONSET/icon_512x512@2x.png" >/dev/null 2>&1
    iconutil -c icns "$ICONSET" -o "$RESOURCES_DIR/AppIcon.icns"
    rm -rf "$ICONSET"
    /usr/libexec/PlistBuddy -c "Set :CFBundleIconFile AppIcon" "$CONTENTS_DIR/Info.plist" 2>/dev/null \
        || /usr/libexec/PlistBuddy -c "Add :CFBundleIconFile string AppIcon" "$CONTENTS_DIR/Info.plist"
fi

echo "▶ Signing app bundle..."
SIGNING_IDENTITY=$(security find-identity -v -p codesigning 2>/dev/null | grep "Apple Development" | head -n 1 | awk -F '"' '{print $2}' || true)
if [ -z "$SIGNING_IDENTITY" ]; then
    SIGNING_IDENTITY="-"
fi
echo "▶ Using Signing Identity: $SIGNING_IDENTITY"
codesign --force --deep --sign "$SIGNING_IDENTITY" "$APP_BUNDLE"

echo "✔ Build succeeded: $APP_BUNDLE"

if [ "$MAKE_DMG" = true ]; then
    DMG_PATH="$BUILD_DIR/${APP_NAME}-v${VERSION}-macOS-arm64.dmg"
    DMG_STAGING="$BUILD_DIR/dmg_staging"
    rm -rf "$DMG_STAGING" "$DMG_PATH"
    mkdir -p "$DMG_STAGING"
    cp -R "$APP_BUNDLE" "$DMG_STAGING/"
    ln -s /Applications "$DMG_STAGING/Applications"
    hdiutil create -volname "AI 面试助手 v${VERSION}" -srcfolder "$DMG_STAGING" -ov -format UDZO "$DMG_PATH" >/dev/null
    rm -rf "$DMG_STAGING"
    echo "✔ DMG created: $DMG_PATH"
fi

if [ "$DO_INSTALL" = true ]; then
    pkill -x "$APP_NAME" 2>/dev/null || true
    sleep 0.3
    mkdir -p "$HOME/Applications"
    rm -rf "$HOME/Applications/${APP_NAME}.app"
    cp -R "$APP_BUNDLE" "$HOME/Applications/${APP_NAME}.app"
    echo "✔ Installed to $HOME/Applications/${APP_NAME}.app"
fi
