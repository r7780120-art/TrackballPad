#!/bin/bash
# 在 macOS 上编译 TrackballPad.app（只需要 Xcode 命令行工具）
# 用法：./build.sh [输出目录]   默认输出到 ./dist-app/TrackballPad.app
set -euo pipefail
cd "$(dirname "$0")"
OUT_DIR="${1:-./dist-app}"
APP="$OUT_DIR/TrackballPad.app"

if ! command -v swiftc >/dev/null 2>&1; then
  echo "找不到 swiftc，请先安装 Xcode 命令行工具：xcode-select --install" >&2
  exit 1
fi

rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Resources/Info.plist "$APP/Contents/Info.plist"

# 应用图标：Resources/AppIcon.png（1024x1024 透明底）→ AppIcon.icns
if [ -f Resources/AppIcon.png ]; then
  ICONSET="$(mktemp -d)/AppIcon.iconset"
  mkdir -p "$ICONSET"
  for size in 16 32 128 256 512; do
    sips -z "$size" "$size" Resources/AppIcon.png --out "$ICONSET/icon_${size}x${size}.png" >/dev/null
    double=$((size * 2))
    sips -z "$double" "$double" Resources/AppIcon.png --out "$ICONSET/icon_${size}x${size}@2x.png" >/dev/null
  done
  iconutil -c icns "$ICONSET" -o "$APP/Contents/Resources/AppIcon.icns"
  rm -rf "$(dirname "$ICONSET")"
  /usr/libexec/PlistBuddy -c "Delete :CFBundleIconFile" "$APP/Contents/Info.plist" >/dev/null 2>&1 || true
  /usr/libexec/PlistBuddy -c "Add :CFBundleIconFile string AppIcon" "$APP/Contents/Info.plist"
fi

SOURCES=$(find Sources -name '*.swift' | sort)
swiftc -swift-version 5 -O -target arm64-apple-macosx12.0 \
  -framework AppKit -framework CoreGraphics -framework Carbon \
  -o "$APP/Contents/MacOS/TrackballPad" $SOURCES

codesign --force --deep --sign - "$APP"
echo "已生成：$APP"
