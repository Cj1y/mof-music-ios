#!/usr/bin/env bash
# 在 Mac 上一键编未签名 IPA（需要装好 Xcode）。
# 用法：./build-ipa.sh
# 产物：./MofMusic-unsigned.ipa（未签名，拿 AltStore/SideStore/Sideloadly 自签）
set -euo pipefail
cd "$(dirname "$0")"

if ! command -v xcodebuild >/dev/null 2>&1; then
  echo "没找到 xcodebuild。先装 Xcode，再跑这个脚本。" >&2
  exit 1
fi

xcodebuild -version

rm -rf build Payload MofMusic-unsigned.ipa

xcodebuild \
  -project MofMusic.xcodeproj \
  -scheme MofMusic \
  -configuration Release \
  -sdk iphoneos \
  -destination 'generic/platform=iOS' \
  -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO \
  CODE_SIGNING_REQUIRED=NO \
  CODE_SIGN_IDENTITY="" \
  build

APP_PATH="$(find build/Build/Products/Release-iphoneos -maxdepth 1 -name '*.app' | head -n 1)"
if [ -z "$APP_PATH" ]; then
  echo "没找到编出来的 .app，看看上面的报错。" >&2
  exit 1
fi

mkdir -p Payload
cp -R "$APP_PATH" Payload/
zip -qry MofMusic-unsigned.ipa Payload
rm -rf Payload

echo "好了：$(pwd)/MofMusic-unsigned.ipa"
ls -lh MofMusic-unsigned.ipa
