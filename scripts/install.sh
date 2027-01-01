#!/usr/bin/env sh
# ZX300 / ZX300A 最终版改版一键恢复脚本
# 用法：在仓库根目录执行  sh scripts/install.sh
# 可选环境变量：ADB=/path/to/adb
set -e

ROOT=$(cd "$(dirname "$0")/.." && pwd)
cd "$ROOT"

if [ -n "$ADB" ]; then
    :
elif [ -x "$ROOT/tools/adb.exe" ]; then
    ADB="$ROOT/tools/adb.exe"
elif command -v adb >/dev/null 2>&1; then
    ADB=adb
else
    echo "ERROR: 找不到 adb；请设置 ADB 环境变量或使用仓库自带 tools/adb.exe" >&2
    exit 1
fi

echo "== 1/5 本地文件完整性校验 =="
if command -v sha256sum >/dev/null 2>&1; then
    sha256sum -c manifest/SHA256SUMS | tail -3
else
    echo "WARN: 本机无 sha256sum，跳过本地校验"
fi

echo "== 2/5 检查设备连接与 USB 模式 =="
DEV=$("$ADB" devices | awk '/device$/ && $1 !~ /^List/ {print $1}')
[ -n "$DEV" ] || { echo "ERROR: 未检测到 ADB 设备" >&2; exit 1; }
MODE=$("$ADB" shell getprop sys.sony.config | tr -d '\r')
[ "$MODE" = "adb" ] || { echo "ERROR: 设备当前为 $MODE 模式，请切到 MTP/ADB" >&2; exit 1; }
"$ADB" shell 'test -f /contents/wampy/config.ini' || {
    echo "ERROR: /contents 未挂载。请插好 SD 卡或切到可访问内置存储的模式后再运行" >&2
    exit 1
}
echo "设备: $DEV (sys.sony.config=$MODE)"

echo "== 3/5 推送 51 个最终版文件 =="
"$ADB" shell 'mount -o remount,rw /system'
while read -r HASH DEVPATH; do
    REL=${DEVPATH#/}
    "$ADB" push "files/$REL" "$DEVPATH" >/dev/null || {
        "$ADB" shell 'mount -o remount,ro /system' 2>/dev/null || true
        echo "ERROR: 推送失败 $DEVPATH" >&2; exit 2
    }
done < manifest/device-SHA256SUMS

echo "== 4/5 恢复文件权限 =="
"$ADB" shell '
chmod 755 /system/bin/mtkbt \
          /system/vendor/sony/bin/HgrmMediaPlayerApp \
          /system/vendor/unknown321/bin/wampy \
          /system/vendor/unknown321/bin/wampy.left \
          /system/vendor/unknown321/bin/wampy.rot
chmod 600 /system/vendor/unknown321/bin/wampy.cfg.user
chmod 644 /system/etc/ld.so.preload /system/lib/libbtdrv.so /system/lib/libzx300_lyric.so \
          /system/vendor/sony/bin/HgrmMediaPlayerApp.appcfg \
          /system/vendor/sony/plugins/platforms/libqeglfs.so
chmod 644 /system/vendor/unknown321/usr/share/wampy/locale/*/LC_MESSAGES/*
chmod 644 /contents/wampy/config.ini /contents/wampy/config.ini.user /contents/wampy/eqSettings.dat \
          /contents/wampy/fonts/font.ttf /contents/wampy/bookmarks/*.json
sync
' || { echo "ERROR: 权限设置失败" >&2; exit 3; }

echo "== 5/5 设备端 SHA-256 校验并恢复只读 =="
"$ADB" push manifest/device-SHA256SUMS /data/local/tmp/zx300-final.sha256 >/dev/null
"$ADB" shell '/system/xbin/busybox sha256sum -c /data/local/tmp/zx300-final.sha256 > /data/local/tmp/zx300-final.verify 2>&1; echo VERIFY_RC=$?'
"$ADB" shell 'cat /data/local/tmp/zx300-final.verify | grep -v ": OK$" || echo "ALL 51 FILES OK"'
"$ADB" shell 'rm /data/local/tmp/zx300-final.sha256 2>/dev/null; rm /data/local/tmp/zx300-final.verify 2>/dev/null; mount -o remount,ro /system; grep " /system " /proc/mounts'
echo "完成。如需立即生效请执行: $ADB reboot"
