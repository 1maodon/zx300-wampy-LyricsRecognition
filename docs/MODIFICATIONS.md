# 改版实现与排障要点

## 设备基线

- 机型：NW-ZX300 / NW-ZX300A（`0x23000004`），固件 V2.02
- 内核：`Linux 3.10.26 SMP PREEMPT / MT8590`
- 序列号：`10456CC5009298`
- ADB 模式：`sys.sony.config = adb`（大容量存储 MSC 模式会断开 ADB）

## 1. 两行 preload 与歌词层

`/system/etc/ld.so.preload`：

```
/lib/libc_stubs.so
/system/lib/libzx300_lyric.so
```

- `/lib/libc_stubs.so`：设备原有 stub 库，未提供副本（属于系统镜像自带）。
- `/system/lib/libzx300_lyric.so`（149064 B，SHA-256 `ed62b874...`）：内嵌歌词读取、虚拟 `.lrc` 生成与毫秒级时间戳 hook。日志中出现 `LOADED zx300_lyric_patch stage12g` 与 `VDIR_ON` 表示生效；`HgrmMediaPlayerApp` 的 `/proc/<pid>/maps` 中可见该库映射。

## 2. Wampy 朝向选择与配置守护

`system/vendor/unknown321/bin/wampy`（6891 B）是 shell 选择脚本：

- 读取 `windowoffset`：`1` → `wampy.left`；其余 → `wampy.rot`（180° 右朝向）。居中选项已从 UI 移除。
- 启动前等待 `/contents/MUSIC` 挂载与 `sys.usb.state = adb` 稳定，避免 USB 切换导致 Qt/QML 崩溃。
- 启动前用只读金本 `wampy.cfg.user` 修复动态锚点 `config.ini.user`；若 `config.ini` 为空、截断或被恢复出厂值，则从锚点还原，随后把 `badboots` 归零。
- 常驻 watchdog：校验配置完整性，防 Wampy `Save()` 先截断后写入造成的瞬时损坏；同步锚点并在 `wampy.left|rot` 退出时自动 relaunch，避免 MTK `hang_detect` 触发 WDT 重启。
- 注意：绝不删除 `/tmp/wampy.sock`（属 Sony `HgrmMediaPlayerApp` 所有），否则 Wampy 会永久卡在等待该 socket。

## 3. 语言补丁

`system/vendor/unknown321/usr/share/wampy/locale/` 下 13 个语言目录（`de`、`en`、`es`、`fr`、`it`、`ja`、`ko`、`pl`、`pt_BR`、`ru`、`vi`、`zh_CN`、`zh_TW`），各含 `LC_MESSAGES/wampy.mo` 与 `range`。`zh_CN/LC_MESSAGES/wampy.mo`（10317 B）提供中文化文案，配合 `config.ini` 的 `language = zh_CN` 生效。

## 4. Wampy 用户配置与资源

- `contents/wampy/config.ini`、`config.ini.user`：`windowoffset = 3`、`language = zh_CN`、`activeskin = cassette`、`bigcover = 1`、`mastervolumetable` 指向 `ov_1288_zx-300.tbl`。
- `contents/wampy/fonts/font.ttf`：中文字体（约 9.6 MB）。
- `contents/wampy/eqSettings.dat`、`bookmarks/bookmark01..10.json`：均衡器与书签。

## 5. 已排除与已回退内容

最终版不包含以下曾尝试过的内容：Remix 主程序与 mods Wi-Fi 插件、wiliwili、Sony 原生 Wi-Fi 内核模块（`compat.ko`、`cfg80211.ko`、`mtk_wmt_wifi_soc.ko`、`wlan_mt.ko`）、`wpa_supplicant`/`wpa_cli`/`iw`、云播放后端（`launcher`、`cloud-music`）、播放保活脚本、磁带附加图片资源。

## 6. 关键排障记录

- **看门狗每约 23 秒循环重启**：`/system/bin/mtkbt` 或 `HgrmMediaPlayerApp` 权限被误设为 644 导致不可执行 → `[BtMw] mtkbt is dead!!` → `hagodaemon` 以 signal 6 退出 → MTK WDT。修复权限为 755 后稳定。
- **USB 大容量存储模式**：切到 MSC 会断开 ADB；操作前先切回 MTP/ADB（`sys.sony.config = adb`）。
- **配置被重置**：检查 `/tmp/wampy_sel.log` 中的 `[restore-from-anchor]` / `[update-anchor]` / `[exec:3]` 与 `config.ini.user`、`wampy.cfg.user` 哈希是否一致。
