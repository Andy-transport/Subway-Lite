#!/bin/bash
# GestaltX 1.2.0 改版单独编译（借 Subway-Lite 的 workflow_dispatch 通道，
# 独立分支 gestaltx-120-mod，不碰 main）。产物按 workflow 的 artifact 路径
# 放到 build/Subway Tools.ipa，内容实际是 GestaltX_1.2.0-mod。
set -euo pipefail
git clone --depth 1 --branch v1.2.0 https://github.com/huami1314/GestaltX.git gx
cd gx
test "$(git rev-parse HEAD)" = "db65cab1c45b8921f76a0f1983da8ee66b0b1a0c"
git apply --check ../gestaltx-mod.patch
git apply ../gestaltx-mod.patch
rustup target add aarch64-apple-ios aarch64-apple-ios-sim
command -v nasm >/dev/null 2>&1 || brew install nasm
command -v cmake >/dev/null 2>&1 || brew install cmake
cd Native/DeviceConsole
./build-xcframework.sh
cd ../..
export BUILD_DATE="$(date -u +%F)"
mkdir -p ../build
.github/scripts/build-ipa.sh "$PWD/../build"
mv "../build/GestaltX_1.2.0.ipa" "../build/Subway Tools.ipa"
ls -lh ../build/
shasum -a 256 "../build/Subway Tools.ipa"
