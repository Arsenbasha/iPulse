#!/bin/zsh
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "$0")" && pwd)"
BUILD_DIR="$PROJECT_DIR/build"
APP_NAME="iPulse"
APP_BUNDLE="$BUILD_DIR/$APP_NAME.app"
DMG_STAGING="$BUILD_DIR/dmg_root"
DMG_TEMP="$BUILD_DIR/${APP_NAME}-rw.dmg"
DMG_FINAL="$PROJECT_DIR/${APP_NAME}.dmg"

echo "==> [1/5] Limpiando carpeta build..."
rm -rf "$BUILD_DIR" "$DMG_FINAL"
mkdir -p "$APP_BUNDLE/Contents/MacOS" "$APP_BUNDLE/Contents/Resources" "$DMG_STAGING"

echo "==> [2/5] Generando icono vectorial (.icns) y fondo del DMG..."
swift "$PROJECT_DIR/scripts/generate_assets.swift" "$BUILD_DIR"
iconutil -c icns "$BUILD_DIR/AppIcon.iconset" -o "$APP_BUNDLE/Contents/Resources/AppIcon.icns"

echo "==> [3/5] Compilando binario nativo optimizado (-O -whole-module-optimization)..."
swiftc -O -whole-module-optimization \
    -parse-as-library \
    -import-objc-header "$PROJECT_DIR/Sources/Bridge.h" \
    "$PROJECT_DIR/Sources/TelemetryEngine.swift" \
    "$PROJECT_DIR/Sources/Localization.swift" \
    "$PROJECT_DIR/Sources/BrowserTabScanner.swift" \
    "$PROJECT_DIR/Sources/SpeedTestEngine.swift" \
    "$PROJECT_DIR/Sources/ThemeManager.swift" \
    "$PROJECT_DIR/Sources/VisualComponents.swift" \
    "$PROJECT_DIR/Sources/DesktopWidgets.swift" \
    "$PROJECT_DIR/Sources/WidgetWindowManager.swift" \
    "$PROJECT_DIR/Sources/PopoverView.swift" \
    "$PROJECT_DIR/Sources/CPUDetailView.swift" \
    "$PROJECT_DIR/Sources/GPUDetailView.swift" \
    "$PROJECT_DIR/Sources/MemoryDetailView.swift" \
    "$PROJECT_DIR/Sources/NetworkDetailView.swift" \
    "$PROJECT_DIR/Sources/DiskDetailView.swift" \
    "$PROJECT_DIR/Sources/DiskManagerService.swift" \
    "$PROJECT_DIR/Sources/DashboardView.swift" \
    "$PROJECT_DIR/Sources/PulseMacApp.swift" \
    -framework Cocoa \
    -framework SwiftUI \
    -framework IOKit \
    -o "$APP_BUNDLE/Contents/MacOS/$APP_NAME"

strip -x "$APP_BUNDLE/Contents/MacOS/$APP_NAME" || true

echo "==> [4/5] Creando Info.plist y firmando aplicación localmente..."
cat > "$APP_BUNDLE/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>es</string>
    <key>CFBundleDisplayName</key>
    <string>iPulse</string>
    <key>CFBundleExecutable</key>
    <string>iPulse</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIdentifier</key>
    <string>com.arsenbasha.ipulse</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>iPulse</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.14.0</string>
    <key>CFBundleVersion</key>
    <string>15</string>
    <key>CFBundleLocalizations</key>
    <array>
        <string>es</string>
        <string>en</string>
        <string>fr</string>
        <string>zh-Hans</string>
        <string>ru</string>
    </array>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>NSAppleEventsUsageDescription</key>
    <string>iPulse solicita acceso de Automatización para identificar los dominios y pestañas exactas (ej. YouTube, GitHub) abiertas en Safari o Chrome dentro del monitor de procesos.</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSSupportsAutomaticGraphicsSwitching</key>
    <true/>
</dict>
</plist>
EOF

codesign --force --deep --sign - "$APP_BUNDLE"

echo "==> [5/5] Construyendo imagen de disco $DMG_FINAL..."
cp -R "$APP_BUNDLE" "$DMG_STAGING/"
ln -s /Applications "$DMG_STAGING/Applications"
mkdir -p "$DMG_STAGING/.background"
cp "$BUILD_DIR/dmg-background.png" "$DMG_STAGING/.background/background.png"

# Create compressed UDZO DMG directly (fast, reliable, zero Finder AppleScript hang)
hdiutil create \
    -volname "$APP_NAME" \
    -srcfolder "$DMG_STAGING" \
    -ov \
    -format UDZO \
    -imagekey zlib-level=9 \
    "$DMG_FINAL"

echo ""
echo "✅ ¡Listo!"
ls -lh "$APP_BUNDLE/Contents/MacOS/$APP_NAME" "$DMG_FINAL"
