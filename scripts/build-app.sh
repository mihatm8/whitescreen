#!/bin/bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$PROJECT_DIR"

# Keep compiler caches with the project, including in restricted build environments.
export CLANG_MODULE_CACHE_PATH="${CLANG_MODULE_CACHE_PATH:-$PROJECT_DIR/.build/module-cache}"
export SWIFTPM_MODULECACHE_OVERRIDE="${SWIFTPM_MODULECACHE_OVERRIDE:-$PROJECT_DIR/.build/module-cache}"
SWIFTPM_OPTIONS=(--cache-path "$PROJECT_DIR/.build/cache" --config-path "$PROJECT_DIR/.build/config" --security-path "$PROJECT_DIR/.build/security")
if [[ "${WHITESCREEN_RESTRICTED_BUILD:-0}" == "1" ]]; then
    SWIFTPM_OPTIONS+=(--disable-sandbox)
fi
build_swift() {
    swift build "${SWIFTPM_OPTIONS[@]}" "$@"
}

BUILD_ARCH="${1:-native}"
APP_VERSION="${APP_VERSION:-1.0.1}"
APP_BUILD="${APP_BUILD:-2}"
APP_PATH="$PROJECT_DIR/dist/Whitescreen.app"

if [[ "$BUILD_ARCH" != "native" && "$BUILD_ARCH" != "universal" ]]; then
    echo "Usage: $0 [native|universal]" >&2
    exit 2
fi

mkdir -p "$APP_PATH/Contents/MacOS" "$APP_PATH/Contents/Resources"

if [[ "$BUILD_ARCH" == "universal" ]]; then
    for ARCH in arm64 x86_64; do
        build_swift --configuration release --product Whitescreen \
            --arch "$ARCH" --scratch-path ".build/$ARCH"
    done
    ARM_BIN="$(build_swift --configuration release --arch arm64 --scratch-path .build/arm64 --show-bin-path)"
    INTEL_BIN="$(build_swift --configuration release --arch x86_64 --scratch-path .build/x86_64 --show-bin-path)"
    lipo -create "$ARM_BIN/Whitescreen" "$INTEL_BIN/Whitescreen" \
        -output "$APP_PATH/Contents/MacOS/Whitescreen"
    for ARCH in arm64 x86_64; do
        lipo "$APP_PATH/Contents/MacOS/Whitescreen" -verify_arch "$ARCH"
    done
else
    NATIVE_ARCH="$(uname -m)"
    # Select Apple silicon even if this shell was launched under Rosetta.
    if [[ "$(/usr/sbin/sysctl -n hw.optional.arm64 2>/dev/null || true)" == "1" ]]; then
        NATIVE_ARCH="arm64"
    fi
    case "$NATIVE_ARCH" in
        arm64|x86_64) ;;
        *) echo "Unsupported Mac architecture: $NATIVE_ARCH" >&2; exit 1 ;;
    esac
    build_swift --configuration release --product Whitescreen --arch "$NATIVE_ARCH"
    BIN_DIR="$(build_swift --configuration release --arch "$NATIVE_ARCH" --show-bin-path)"
    cp "$BIN_DIR/Whitescreen" "$APP_PATH/Contents/MacOS/Whitescreen"
    lipo "$APP_PATH/Contents/MacOS/Whitescreen" -verify_arch "$NATIVE_ARCH"
fi

cp Resources/Info.plist "$APP_PATH/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleShortVersionString $APP_VERSION" "$APP_PATH/Contents/Info.plist"
/usr/libexec/PlistBuddy -c "Set :CFBundleVersion $APP_BUILD" "$APP_PATH/Contents/Info.plist"

plutil -lint "$APP_PATH/Contents/Info.plist"
if [[ "$(/usr/libexec/PlistBuddy -c 'Print :LSRequiresNativeExecution' "$APP_PATH/Contents/Info.plist")" != "true" ]] ||
   [[ "$(/usr/libexec/PlistBuddy -c 'Print :LSArchitecturePriority:0' "$APP_PATH/Contents/Info.plist")" != "arm64" ]] ||
   [[ "$(/usr/libexec/PlistBuddy -c 'Print :LSArchitecturePriority:1' "$APP_PATH/Contents/Info.plist")" != "x86_64" ]]; then
    echo "App metadata must require native execution and prefer arm64, then x86_64." >&2
    exit 1
fi

ICON_DIR="$PROJECT_DIR/.build/icon"
mkdir -p "$ICON_DIR/AppIcon.iconset"
swift scripts/generate-icon.swift "$ICON_DIR/icon-1024.png"
for SIZE in 16 32 128 256 512; do
    sips -z "$SIZE" "$SIZE" "$ICON_DIR/icon-1024.png" \
        --out "$ICON_DIR/AppIcon.iconset/icon_${SIZE}x${SIZE}.png" >/dev/null
    DOUBLE_SIZE=$((SIZE * 2))
    sips -z "$DOUBLE_SIZE" "$DOUBLE_SIZE" "$ICON_DIR/icon-1024.png" \
        --out "$ICON_DIR/AppIcon.iconset/icon_${SIZE}x${SIZE}@2x.png" >/dev/null
done
iconutil -c icns "$ICON_DIR/AppIcon.iconset" -o "$APP_PATH/Contents/Resources/AppIcon.icns"

codesign --force --sign - --timestamp=none "$APP_PATH"
codesign --verify --strict "$APP_PATH"

ZIP_NAME="Whitescreen-macOS-${BUILD_ARCH}.zip"
ditto -c -k --sequesterRsrc --keepParent "$APP_PATH" "$PROJECT_DIR/dist/$ZIP_NAME"
(cd dist && shasum -a 256 "$ZIP_NAME" > "$ZIP_NAME.sha256")
echo "Built $APP_PATH"
echo "Packaged $PROJECT_DIR/dist/$ZIP_NAME"
