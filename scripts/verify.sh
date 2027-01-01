#!/usr/bin/env sh
# 只读核验：比对设备当前文件与最终版清单，不修改设备任何内容
set -e
ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT"
if [ -n "$ADB" ]; then
    :
elif [ -x "$ROOT/tools/adb.exe" ]; then
    ADB="$ROOT/tools/adb.exe"
else
    ADB=adb
fi
echo "== 本地清单校验 =="
sha256sum -c manifest/SHA256SUMS | grep -v ': OK$' || echo "LOCAL OK (51/51)"
echo "== 设备只读比对 =="
"$ADB" devices | awk '/device$/ && $1 !~ /^List/ {print "DEVICE: "$1}'
"$ADB" push manifest/device-SHA256SUMS /data/local/tmp/zx300-verify.sha256 >/dev/null
"$ADB" shell '/system/xbin/busybox sha256sum -c /data/local/tmp/zx300-verify.sha256 2>&1 | grep -v ": OK$" || echo "DEVICE OK (51/51)"'
"$ADB" shell 'rm /data/local/tmp/zx300-verify.sha256 2>/dev/null; echo "preload:"; cat /system/etc/ld.so.preload; echo "mount:"; grep " /system " /proc/mounts'
