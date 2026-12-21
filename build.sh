#!/bin/bash
# 編譯「Stackvane」.app（Apple 晶片 + Intel 通用版）
#
#   bash build.sh            → 在專案資料夾產生 Stackvane.app
#   bash build.sh --install  → 編好後放到 /Applications/自製小工具/Stackvane.app 並重新啟動
#
# 需要 Xcode 命令列工具（xcode-select --install）。
set -e
cd "$(dirname "$0")"

APP="Stackvane.app"
EXE="Stackvane"
VERSION="2.27.0"
MIN_MACOS="14.0"
BUILD_DIR=".build"
INSTALL_DIR="/Applications/自製小工具"

rm -rf "$APP" "$BUILD_DIR"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" "$BUILD_DIR"

echo "編譯 Apple 晶片版…"
swiftc -O -target "arm64-apple-macos$MIN_MACOS" Sources/*.swift -o "$BUILD_DIR/$EXE-arm64"
echo "編譯 Intel 版…"
swiftc -O -target "x86_64-apple-macos$MIN_MACOS" Sources/*.swift -o "$BUILD_DIR/$EXE-x86_64"
lipo -create "$BUILD_DIR/$EXE-arm64" "$BUILD_DIR/$EXE-x86_64" -output "$APP/Contents/MacOS/$EXE"

# App 圖示（重畫：swift tools/make_icon.swift /tmp/x && iconutil -c icns /tmp/x/AppIcon.iconset -o Icon/AppIcon.icns）
cp Icon/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
cp Resources/vendor-recipes.json "$APP/Contents/Resources/"
cp Resources/installomator-recipes.json "$APP/Contents/Resources/"
cp CHANGELOG.md "$APP/Contents/Resources/"
rm -rf "$APP/Contents/Resources/OpenUpdaterRecipes" && cp -R Resources/OpenUpdaterRecipes "$APP/Contents/Resources/"

# 翻譯：Resources/<語言>.lproj 會自動放進 App
cp -R Resources/*.lproj "$APP/Contents/Resources/"
LOCALIZATIONS=""
for dir in Resources/*.lproj; do
    LOCALIZATIONS+="        <string>$(basename "$dir" .lproj)</string>"$'\n'
done

cat > "$APP/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIdentifier</key><string>local.stackvane</string>
    <key>CFBundleName</key><string>Stackvane</string>
    <key>CFBundleDisplayName</key><string>Stackvane</string>
    <key>CFBundleExecutable</key><string>$EXE</string>
    <key>CFBundlePackageType</key><string>APPL</string>
    <key>CFBundleIconFile</key><string>AppIcon</string>
    <key>CFBundleShortVersionString</key><string>$VERSION</string>
    <key>CFBundleVersion</key><string>$VERSION</string>
    <key>CFBundleDevelopmentRegion</key><string>en</string>
    <key>CFBundleLocalizations</key>
    <array>
${LOCALIZATIONS}    </array>
    <key>LSMinimumSystemVersion</key><string>$MIN_MACOS</string>
    <key>LSUIElement</key><true/>
    <key>NSAppleEventsUsageDescription</key><string>Stackvane quits apps such as Alfred or Docker before Homebrew updates them, so they can be replaced safely.</string>
    <key>NSHumanReadableCopyright</key><string>自製小工具</string>
    <key>CFBundleURLTypes</key>
    <array>
        <dict>
            <key>CFBundleURLName</key><string>local.stackvane</string>
            <key>CFBundleURLSchemes</key><array><string>stackvane</string></array>
        </dict>
    </array>
</dict>
</plist>
EOF

# 用鑰匙圈裡的「Local Code Signing」簽章，每次編譯身分都一樣；沒有的話改用臨時簽章
SIGN_IDENTITY="${ZHUKONG_SIGN_IDENTITY:-Local Code Signing}"
if security find-certificate -c "$SIGN_IDENTITY" >/dev/null 2>&1; then
    echo "用「$SIGN_IDENTITY」簽章…"
    codesign --force --deep -s "$SIGN_IDENTITY" "$APP"
else
    echo "找不到「$SIGN_IDENTITY」憑證，改用臨時簽章。"
    codesign --force --deep -s - "$APP"
fi
rm -rf "$BUILD_DIR"
echo "完成：$APP（版本 $VERSION）"

if [ "$1" = "--install" ]; then
    pkill -x "$EXE" 2>/dev/null && sleep 1 || true
    rm -rf "$INSTALL_DIR/$APP"
    mv "$APP" "$INSTALL_DIR/$APP"
    /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$INSTALL_DIR/$APP"
    open "$INSTALL_DIR/$APP"
    echo "已安裝並啟動：$INSTALL_DIR/$APP"
fi
