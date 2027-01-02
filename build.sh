#!/bin/bash
# 編譯「Stackvane」.app（Apple 晶片 + Intel 通用版）
#
#   bash build.sh            → 在專案資料夾產生 Stackvane.app
#   bash build.sh --release  → 另外做出 Stackvane.zip（給 App 內的更新用）和 Stackvane.dmg（給大家下載安裝）
#   bash build.sh --install  → 編好後安裝並重新啟動（已安裝過就裝回原位置，否則 /Applications；STACKVANE_INSTALL_DIR 可指定）
#
# 需要 Xcode 命令列工具（xcode-select --install）。
set -e
cd "$(dirname "$0")"
# 先檢查需要的工具（macOS 版本、Command Line Tools、Swift），缺少時會引導安裝
source tools/preflight.sh
preflight_build

APP="Stackvane.app"
EXE="Stackvane"
VERSION="2.39.0"
MIN_MACOS="14.0"
BUILD_DIR=".build"
# 已經裝過就裝回原來的位置（不算專案資料夾裡剛編好的那份）
HERE="$(cd "$(dirname "$0")" && pwd)"
FOUND="$(mdfind "kMDItemCFBundleIdentifier == 'local.stackvane'" 2>/dev/null | grep -v "^$HERE/" | grep "/Stackvane.app$" | head -1)"
# Spotlight 剛安裝完可能還沒索引到：改看正在執行的那份，再看專案旁邊有沒有
[ -d "$FOUND" ] || FOUND="$(ps -axo comm= | sed -n "s#/Contents/MacOS/$EXE\$##p" | grep "/Stackvane.app$" | grep -v "^$HERE/" | head -1)"
[ -d "$FOUND" ] || FOUND="$(dirname "$HERE")/$APP"
[ -d "$FOUND" ] || FOUND=""
INSTALL_DIR="${STACKVANE_INSTALL_DIR:-${FOUND:+$(dirname "$FOUND")}}"
INSTALL_DIR="${INSTALL_DIR:-/Applications}"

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
cp Resources/stackvane "$APP/Contents/Resources/"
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
    <key>NSHumanReadableCopyright</key><string>© 2026 Stackvane contributors. MIT License.</string>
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

# --options runtime：不讓其他程式把程式碼塞進 Stackvane（它可以讀鑰匙圈裡的管理員密碼）
# 用鑰匙圈裡的「Local Code Signing」簽章，每次編譯身分都一樣；沒有的話改用臨時簽章
SIGN_IDENTITY="${STACKVANE_SIGN_IDENTITY:-${ZHUKONG_SIGN_IDENTITY:-Local Code Signing}}"
if security find-certificate -c "$SIGN_IDENTITY" >/dev/null 2>&1; then
    echo "用「${SIGN_IDENTITY}」簽章…"
    codesign --force --deep --options runtime --entitlements tools/Stackvane.entitlements -s "$SIGN_IDENTITY" "$APP"
else
    echo "找不到「${SIGN_IDENTITY}」憑證，改用臨時簽章。"
    codesign --force --deep --options runtime --entitlements tools/Stackvane.entitlements -s - "$APP"
fi
rm -rf "$BUILD_DIR"
echo "完成：${APP}（版本 ${VERSION}）"

if [ "$1" = "--install" ]; then
    pkill -x "$EXE" 2>/dev/null && sleep 1 || true
    # 新的先放到同一個資料夾，放好了才換掉舊的；中途失敗時舊的還在
    rm -rf "$INSTALL_DIR/$APP.stackvane-new"
    ditto "$APP" "$INSTALL_DIR/$APP.stackvane-new"
    rm -rf "$INSTALL_DIR/$APP"
    mv "$INSTALL_DIR/$APP.stackvane-new" "$INSTALL_DIR/$APP"
    rm -rf "$APP"
    /System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$INSTALL_DIR/$APP"
    open "$INSTALL_DIR/$APP"
    echo "已安裝並啟動：$INSTALL_DIR/$APP"
fi

if [ "$1" = "--release" ]; then
    # zip：Stackvane 從 GitHub 更新自己時下載的檔案（不含 ._ 檔和延伸屬性）
    rm -f Stackvane.zip
    ditto -c -k --norsrc --noextattr --noqtn --keepParent "$APP" Stackvane.zip
    echo "發佈用：Stackvane.zip"
    # 磁碟映像檔：App 加上「應用程式」的捷徑，拖一下就裝好（做法同 Hopsheet）
    rm -f Stackvane.dmg
    STAGE=$(mktemp -d)
    ditto --norsrc --noextattr --noqtn "$APP" "$STAGE/$APP"
    ln -s /Applications "$STAGE/Applications"
    hdiutil create -quiet -volname "Stackvane $VERSION" -srcfolder "$STAGE" -fs HFS+ -format UDZO -ov Stackvane.dmg
    rm -rf "$STAGE"
    codesign --force --sign "$SIGN_IDENTITY" Stackvane.dmg 2>/dev/null || true
    echo "發佈用：Stackvane.dmg"
fi
