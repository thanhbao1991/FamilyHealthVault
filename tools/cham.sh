#!/usr/bin/env bash
# Chạy trong ios/: cham.sh to|nho — đi một vòng app bằng bài thử giao diện, ảnh + nhật ký ở /tmp/cham.
set -euo pipefail
mkdir -p /tmp/cham
RT() { xcrun simctl list runtimes | grep -oE 'com.apple.CoreSimulator.SimRuntime.iOS-[0-9-]+' | sort -t- -k2,2n -k3,3n; }
if [ "$1" = to ]; then
  LOAI=$(xcrun simctl list devicetypes | grep -oE 'com.apple.CoreSimulator.SimDeviceType.iPhone-1[67]-Pro-Max' | sort -V | tail -1); BAN=$(RT | tail -1)
else LOAI=com.apple.CoreSimulator.SimDeviceType.iPhone-SE-3rd-generation; BAN=$(RT | head -1); fi
echo "Máy: $LOAI · $BAN"
U=$(xcrun simctl create thu "$LOAI" "$BAN"); xcrun simctl boot "$U"; xcrun simctl bootstatus "$U" >/dev/null
xcrun simctl status_bar "$U" override --time 9:41 --batteryState charged --batteryLevel 100 --wifiBars 3 --cellularBars 4 || true
chay() { xcodebuild test -project FamilyHealth.xcodeproj -scheme ChamThu -destination "id=$U" -derivedDataPath build CODE_SIGNING_ALLOWED=NO > /tmp/cham/log.txt 2>&1; }
# Máy ảo trên runner Intel thỉnh thoảng treo trước khi bài thử kịp chạy → chỉ trường hợp đó mới chạy lại.
chay || { grep -q 'before establishing connection' /tmp/cham/log.txt && chay; } || { grep -E 'error:|CÁC NÚT|Test Case|Executed' /tmp/cham/log.txt | head -60; tail -30 /tmp/cham/log.txt; exit 1; }
grep -E 'Test Case|Executed' /tmp/cham/log.txt
