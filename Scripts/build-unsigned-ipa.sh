#!/usr/bin/env bash
# 在 macOS 上构建两个未签名 .app 并打成 .ipa。
#
# 只做一件事：把 Swift 源码编成 Payload/Parent.app 与 Payload/Child.app，
# 再 zip 成 ipa。签名留给你自己用 SideStore / AltStore / Sideloadly 做，
# 本脚本刻意不碰证书，所以产物在 iOS 上必须自签后才能装。
#
# 需要：macOS + Xcode（命令行工具齐全）。Xcode 26 才有 Liquid Glass，
# 低版本 Xcode 会自动加 -DNO_LIQUID_GLASS 走降级材质，代码里已隔离。

set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

if ! command -v xcodebuild >/dev/null 2>&1; then
  echo "缺少 xcodebuild：这台机器不是 macOS 或没装 Xcode 命令行工具。" >&2
  exit 1
fi

PROJECT="SmallPoints.xcodeproj"
CONFIG="Release"
BUILD_DIR="${ROOT}/build"
DIST_DIR="${ROOT}/dist"

SDK_VERSION="$(xcrun --sdk iphoneos --show-sdk-version)"
echo "==> iPhoneOS SDK ${SDK_VERSION}"

SWIFT_EXTRA_FLAGS=""
if [ "${SDK_VERSION%%.*}" -lt 26 ]; then
  SWIFT_EXTRA_FLAGS="-DNO_LIQUID_GLASS"
  echo "==> SDK 低于 26，本次构建关闭 Liquid Glass，使用 .ultraThinMaterial 降级材质"
else
  echo "==> SDK 支持 UIGlassEffect，本次构建启用液态玻璃"
fi

rm -rf "$BUILD_DIR" "$DIST_DIR"
mkdir -p "$BUILD_DIR" "$DIST_DIR"

package_target () {
  local scheme="$1"
  local ipa_name="$2"

  echo "==> 构建 ${scheme}"
  set +e
  xcodebuild \
    -project "$PROJECT" \
    -scheme "$scheme" \
    -configuration "$CONFIG" \
    -sdk iphoneos \
    -derivedDataPath "$BUILD_DIR" \
    CODE_SIGNING_ALLOWED=NO \
    CODE_SIGNING_REQUIRED=NO \
    CODE_SIGN_IDENTITY="" \
    CODE_SIGN_ENTITLEMENTS="" \
    ENABLE_BITCODE=NO \
    OTHER_SWIFT_FLAGS="$SWIFT_EXTRA_FLAGS" \
    build 2>&1 | tee "${BUILD_DIR}/xcodebuild-${scheme}.log"
  local rc=${PIPESTATUS[0]}
  set -e
  if [ "${rc}" -ne 0 ]; then
    echo "xcodebuild 失败（${scheme}，退出码 ${rc}）。关键错误行：" >&2
    grep -nE "error:|The following build commands failed|ProcessInfoPlistFile|warning: " "${BUILD_DIR}/xcodebuild-${scheme}.log" | tail -n 40 >&2
    exit "${rc}"
  fi

  local app_path="${BUILD_DIR}/Build/Products/${CONFIG}-iphoneos/${scheme}.app"
  if [ ! -d "$app_path" ]; then
    echo "构建产物不存在：${app_path}" >&2
    exit 1
  fi

  local work="${DIST_DIR}/${scheme}-ipa"
  rm -rf "$work"
  mkdir -p "${work}/Payload"
  cp -R "$app_path" "${work}/Payload/${scheme}.app"
  ( cd "$work" && zip -qr "${DIST_DIR}/${ipa_name}" Payload )
  rm -rf "$work"

  echo "==> ${DIST_DIR}/${ipa_name}"
}

package_target "Parent" "xiaogongfen-parent-unsigned.ipa"
package_target "Child" "xiaogongfen-child-unsigned.ipa"

echo "==> 展开检查产物结构"
for ipa in "$DIST_DIR"/*.ipa; do
  echo "--- $(basename "$ipa")"
  unzip -l "$ipa" | sed -n '1,12p'
done

echo "完成：两个未签名 ipa 在 ${DIST_DIR}"
