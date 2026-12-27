#!/usr/bin/env bash
# Chạy trên máy macOS của GitHub, trong thư mục ios/: chọn Xcode 26 mới nhất, tải XcodeGen (kiểm SHA-256), sinh project.
set -euo pipefail
XC=$(ls -d /Applications/Xcode_26.*.app | grep -viE 'beta|release_candidate|_rc' | sort -V | tail -1)
sudo xcode-select -s "$XC"; xcodebuild -version
curl -fsSL --retry 3 -o "$RUNNER_TEMP/xcodegen.zip" "https://github.com/yonaskolb/XcodeGen/releases/download/${XCODEGEN_VERSION}/xcodegen.zip"
echo "${XCODEGEN_SHA256}  $RUNNER_TEMP/xcodegen.zip" | shasum -a 256 -c -
unzip -q -o "$RUNNER_TEMP/xcodegen.zip" -d "$RUNNER_TEMP"
"$RUNNER_TEMP/xcodegen/bin/xcodegen" generate
