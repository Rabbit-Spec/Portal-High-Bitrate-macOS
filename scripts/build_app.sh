#!/bin/bash
set -euo pipefail

HERE="$(cd "$(dirname "$0")/.." && pwd)"
BUILD_DIR="/tmp/portal-high-bitrate-build"
ICON_TMP_DIR="/tmp/portal-high-bitrate-icons"
APP_NAME="Portal High Bitrate"
EXEC_NAME="Portal-High-Bitrate"
DMG_BASE="Portal-High-Bitrate"

# 读取并严格校验版本号（纯三段数字 X.Y.Z，符合 Apple CFBundleShortVersionString 规范）
VERSION_FILE="$HERE/VERSION"
if [ ! -f "$VERSION_FILE" ]; then
    echo "0.1.13" > "$VERSION_FILE"
fi
VERSION=$(tr -d '[:space:]' < "$VERSION_FILE")
if ! [[ "$VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
    echo "VERSION 文件格式不合规: '$VERSION'（仅允许纯三段数字 X.Y.Z，测试版请使用参数 beta）" >&2
    exit 1
fi

# 读取或初始化全局单调递增构建号（CFBundleVersion，每次构建自动 +1）
BUILD_NUMBER_FILE="$HERE/BUILD_NUMBER"
if [ ! -f "$BUILD_NUMBER_FILE" ]; then
    echo "100" > "$BUILD_NUMBER_FILE"
fi
BUILD_NUM=$(tr -d '[:space:]' < "$BUILD_NUMBER_FILE")
if ! [[ "$BUILD_NUM" =~ ^[0-9]+$ ]]; then
    echo "BUILD_NUMBER 文件格式不合规: '$BUILD_NUM'（仅允许纯整数）" >&2
    exit 1
fi

# 通道参数：release（默认，正式版）| beta（测试版，Release 优化编译）| debug（开发调试）
CHANNEL="${1:-release}"
case "$CHANNEL" in
    release|beta)
        CONFIGURATION="release"
        CONFIG_FLAG="-c release"
        ;;
    debug)
        CONFIGURATION="debug"
        CONFIG_FLAG="-c debug"
        ;;
    *)
        echo "未知构建通道: '$CHANNEL'（仅支持 release | beta | debug）" >&2
        exit 1
        ;;
esac

BUNDLE_DIR="$HERE/build/$APP_NAME.app"
CONTENTS_DIR="$BUNDLE_DIR/Contents"
MACOS_DIR="$CONTENTS_DIR/MacOS"
RESOURCES_DIR="$CONTENTS_DIR/Resources"

echo "正在编译 $APP_NAME v$VERSION (Build $BUILD_NUM, 通道: $CHANNEL, 编译模式: $CONFIGURATION, Universal: arm64 + x86_64)..."

TMPDIR=/tmp \
DARWIN_USER_TEMP_DIR=/tmp \
DARWIN_USER_CACHE_DIR=/tmp \
CLANG_MODULE_CACHE_PATH=/tmp/clang-cache \
/Library/Developer/CommandLineTools/usr/bin/swift build \
    --package-path "$HERE" \
    --scratch-path "$BUILD_DIR" \
    --disable-sandbox \
    $CONFIG_FLAG \
    --arch arm64 \
    --arch x86_64 \
    -Xswiftc -module-cache-path -Xswiftc /tmp/clang-cache

BIN_DIR=$(TMPDIR=/tmp DARWIN_USER_TEMP_DIR=/tmp DARWIN_USER_CACHE_DIR=/tmp CLANG_MODULE_CACHE_PATH=/tmp/clang-cache /Library/Developer/CommandLineTools/usr/bin/swift build --package-path "$HERE" --scratch-path "$BUILD_DIR" --show-bin-path $CONFIG_FLAG --arch arm64 --arch x86_64)
BIN_PATH="$BIN_DIR/$EXEC_NAME"

echo "正在组装 Universal 应用包 ($APP_NAME.app)..."
rm -rf "$BUNDLE_DIR" "$HERE/build/Portal-High-Bitrate.app" "$ICON_TMP_DIR"
mkdir -p "$MACOS_DIR" "$RESOURCES_DIR" "$ICON_TMP_DIR"

cp "$BIN_PATH" "$MACOS_DIR/$EXEC_NAME"
chmod +x "$MACOS_DIR/$EXEC_NAME"

/usr/bin/clang -O2 -Wall -Wextra -arch arm64 -arch x86_64 \
    -DPORTAL_BRAND_STANDALONE -DPORTAL_ROLE_BYPASS -I"$HERE/scripts" \
    "$HERE/scripts/portal_engine.c" \
    -o "$RESOURCES_DIR/portal_engine"
chmod 755 "$RESOURCES_DIR/portal_engine"

if [ -f "$HERE/Resources/manifest.json" ]; then
    cp "$HERE/Resources/manifest.json" "$RESOURCES_DIR/manifest.json"
fi
if [ -f "$HERE/Resources/ieee_oui.tsv" ]; then
    cp "$HERE/Resources/ieee_oui.tsv" "$RESOURCES_DIR/ieee_oui.tsv"
fi
for suffix in Light Dark; do
    if [ -f "$HERE/Resources/PSPortalIcon-${suffix}-1024.png" ]; then
        cp "$HERE/Resources/PSPortalIcon-${suffix}-1024.png" "$RESOURCES_DIR/"
    fi
done

echo "校验通用二进制架构:"
/usr/bin/lipo -info "$MACOS_DIR/$EXEC_NAME"
/usr/bin/lipo -info "$RESOURCES_DIR/portal_engine"

echo "正在生成自适应浅/深色应用图标 (AppIcon.icns & Assets.car)..."
"$MACOS_DIR/$EXEC_NAME" --generate-icons "$ICON_TMP_DIR"
/usr/bin/iconutil -c icns "$ICON_TMP_DIR/AppIcon-Light.iconset" -o "$RESOURCES_DIR/AppIcon-Light.icns"
/usr/bin/iconutil -c icns "$ICON_TMP_DIR/AppIcon-Dark.iconset" -o "$RESOURCES_DIR/AppIcon-Dark.icns"
cp "$RESOURCES_DIR/AppIcon-Light.icns" "$RESOURCES_DIR/AppIcon.icns"

# 生成支持 macOS 26+ 系统深浅色模式自适应切换的 Assets.car (Icon Composer AppIcon.icon)
ICON_BUNDLE_DIR="$ICON_TMP_DIR/AppIcon.icon"
mkdir -p "$ICON_BUNDLE_DIR/Assets"
cp "$ICON_TMP_DIR/AppIcon-Composer-Light-1024.png" "$ICON_BUNDLE_DIR/Assets/AppIcon-Light-1024.png"
cp "$ICON_TMP_DIR/AppIcon-Composer-Dark-1024.png" "$ICON_BUNDLE_DIR/Assets/AppIcon-Dark-1024.png"
cat << 'ICONJSON' > "$ICON_BUNDLE_DIR/icon.json"
{
  "fill-specializations" : [
    {
      "value" : {
        "solid" : "extended-srgb:0.96863,0.95686,0.92549,1.00000"
      }
    },
    {
      "appearance" : "dark",
      "value" : {
        "solid" : "extended-srgb:0.09412,0.11373,0.14510,1.00000"
      }
    }
  ],
  "groups" : [
    {
      "layers" : [
        {
          "glass" : false,
          "hidden-specializations" : [
            {
              "value" : false
            },
            {
              "appearance" : "dark",
              "value" : true
            }
          ],
          "image-name" : "AppIcon-Light-1024.png",
          "name" : "AppIcon-Light-1024"
        },
        {
          "glass" : false,
          "hidden-specializations" : [
            {
              "value" : true
            },
            {
              "appearance" : "dark",
              "value" : false
            }
          ],
          "image-name" : "AppIcon-Dark-1024.png",
          "name" : "AppIcon-Dark-1024"
        }
      ],
      "shadow" : {
        "kind" : "none",
        "opacity" : 0
      },
      "translucency" : {
        "enabled" : false,
        "value" : 0
      }
    }
  ],
  "supported-platforms" : {
    "squares" : [
      "macOS"
    ]
  }
}
ICONJSON

/usr/bin/xcrun actool "$ICON_BUNDLE_DIR" \
    --compile "$RESOURCES_DIR" \
    --output-format human-readable-text \
    --notices --warnings --errors \
    --output-partial-info-plist "$ICON_TMP_DIR/assetcatalog_generated_info.plist" \
    --app-icon AppIcon \
    --include-all-app-icons \
    --enable-on-demand-resources NO \
    --development-region zh-Hans \
    --target-device mac \
    --minimum-deployment-target 26.0 \
    --platform macosx

if [ ! -s "$RESOURCES_DIR/Assets.car" ]; then
    echo "Assets.car 未能生成" >&2
    exit 1
fi
if [ ! -f "$RESOURCES_DIR/AppIcon.icns" ]; then
    cp "$RESOURCES_DIR/AppIcon-Light.icns" "$RESOURCES_DIR/AppIcon.icns"
fi

cat << EOF > "$CONTENTS_DIR/Info.plist"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleExecutable</key>
    <string>$EXEC_NAME</string>
    <key>CFBundleIdentifier</key>
    <string>com.rabbit.portal-high-bitrate</string>
    <key>CFBundleName</key>
    <string>$APP_NAME</string>
    <key>CFBundleDisplayName</key>
    <string>$APP_NAME</string>
    <key>CFBundleIconFile</key>
    <string>AppIcon</string>
    <key>CFBundleIconName</key>
    <string>AppIcon</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>$VERSION</string>
    <key>CFBundleVersion</key>
    <string>$BUILD_NUM</string>
    <key>PortalHighBitrateChannel</key>
    <string>$CHANNEL</string>
    <key>LSMinimumSystemVersion</key>
    <string>13.0</string>
    <key>NSHighResolutionCapable</key>
    <true/>
    <key>NSAppTransportSecurity</key>
    <dict>
        <key>NSAllowsLocalNetworking</key>
        <true/>
    </dict>
    <key>NSLocalNetworkUsageDescription</key>
    <string>Portal High Bitrate 需要访问局域网以扫描 PS5 / PS Portal 设备并执行局域网串流码率增强。</string>
</dict>
</plist>
EOF

echo "正在进行代码签名与完整性校验..."
/usr/bin/xattr -cr "$BUNDLE_DIR"
/usr/bin/codesign --force -s - -i "com.rabbit.portal-high-bitrate.engine" "$RESOURCES_DIR/portal_engine"
/usr/bin/codesign --force -s - -r='designated => identifier "com.rabbit.portal-high-bitrate"' "$BUNDLE_DIR"
/usr/bin/codesign --verify --deep --strict --verbose=2 "$BUNDLE_DIR"
/usr/bin/touch "$BUNDLE_DIR"
/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister -f "$BUNDLE_DIR" 2>/dev/null || true

if [ "$CHANNEL" = "release" ]; then
    DMG_NAME="$DMG_BASE-v$VERSION.dmg"
else
    DMG_NAME="$DMG_BASE-v$VERSION-$CHANNEL.$BUILD_NUM.dmg"
fi

echo "正在打包通用版 DMG ($DMG_NAME)..."
DMG_STAGING="/tmp/portal-high-bitrate-dmg"
rm -rf "$DMG_STAGING"
mkdir -p "$DMG_STAGING"
cp -R "$BUNDLE_DIR" "$DMG_STAGING/$APP_NAME.app"
ln -s /Applications "$DMG_STAGING/Applications"

DMG_OUTPUT="$HERE/build/$DMG_NAME"
rm -f "$DMG_OUTPUT"
/usr/bin/hdiutil create -volname "$APP_NAME" -srcfolder "$DMG_STAGING" -ov -format UDZO "$DMG_OUTPUT" -quiet
/usr/bin/xattr -c "$DMG_OUTPUT" 2>/dev/null || true

rm -rf "$DMG_STAGING" "$ICON_TMP_DIR"
echo "构建完成: $BUNDLE_DIR"
echo "安装包就绪: $DMG_OUTPUT"

# 下次编译仅自动递增全局 Build 号；VERSION 保持纯 X.Y.Z，发版切周期时手动修改
NEXT_BUILD=$((BUILD_NUM + 1))
echo "$NEXT_BUILD" > "$BUILD_NUMBER_FILE"
echo "下一次构建号将自动递增为: Build $NEXT_BUILD (当前 VERSION 保持 v$VERSION)"
