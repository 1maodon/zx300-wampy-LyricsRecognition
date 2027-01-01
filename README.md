# ZX300 / ZX300A Wampy 最终版改版包

针对 **Sony NW-ZX300 / NW-ZX300A（V2.02，MT8590，Linux 3.10.26）** 的最终设备改版快照。
此仓库是 2026-12-31 21:15 安装 Remix / Wi-Fi 插件前的完整只读备份，并已于 2027-01-01 回退验证为当前设备最终状态（51/51 SHA-256 一致）。

**不包含** Remix、wiliwili、原生 Wi-Fi 驱动与云播放后端；仅保留下面列出的 Wampy / 歌词层改版。

## 保留的改版

| 改版项 | 实现 |
|---|---|
| Wampy 中文语言补丁 | 13 个语言目录 `.mo` + `range`，默认 `language = zh_CN` |
| 180° 界面旋转 | `wampy` 朝向选择脚本 + `wampy.left` / `wampy.rot`，`windowoffset = 3` 启动 `wampy.rot`；右朝向居中选项已移除 |
| 窗口位置 | `config.ini` / `config.ini.user` 中 `windowoffset = 3`，`activeskin = cassette`、`bigcover = 1` |
| 配置防重置锚点 | `wampy.cfg.user` 只读金本 + `config.ini.user` 动态锚点 + watchdog 自动修复与 relaunch |
| 内嵌歌词读取 | 两行 `/system/etc/ld.so.preload`：`/lib/libc_stubs.so`、`/system/lib/libzx300_lyric.so` |
| 虚拟 `.lrc` 文件生成 | `libzx300_lyric.so` 的 VDIR_ON 逻辑 |
| 毫秒级歌词读取 | `libzx300_lyric.so` 的 `zx300_lyric_patch` |

技术细节见 [docs/MODIFICATIONS.md](docs/MODIFICATIONS.md)。

## 目录结构

```
files/                     51 个文件的设备路径镜像（system/ 与 contents/）
manifest/SHA256SUMS        仓库相对路径校验清单（本地 sha256sum -c 可用）
manifest/device-SHA256SUMS 设备绝对路径校验清单
manifest/FILE_PERMISSIONS  每个文件在设备上的权限
manifest/BACKUP_MANIFEST.txt 回退当日的原始备份清单与预检记录
scripts/install.sh         一键恢复到设备（推送 + 权限 + 校验 + 恢复 /system 只读）
scripts/verify.sh          只读核验设备当前状态，不做任何写入
tools/                     Windows 版 adb.exe 及所依赖 DLL、NOTICE.txt
docs/MODIFICATIONS.md      各改版实现与排障要点
```

## 使用

设备需处于 **MTP/ADB 模式**（`sys.sony.config = adb`）且 `/contents` 已挂载，USB 线连接稳定。

```sh
# 只读核验当前设备是否为最终版
sh scripts/verify.sh

# 恢复到最终版（会写入 /system 与 /contents，完成后自动恢复 /system 只读）
sh scripts/install.sh

# 若需立即重启生效
tools/adb.exe reboot
```

Windows 下可在 Git Bash 执行；也可指定系统已有的 adb：`ADB=/path/to/adb sh scripts/install.sh`。

## 权限基线

`755`：`/system/bin/mtkbt`、`HgrmMediaPlayerApp`、`wampy`、`wampy.left`、`wampy.rot`
`600`：`/system/vendor/unknown321/bin/wampy.cfg.user`
`644`：其余库、配置、语言与资源文件

权限错误会导致 `mtkbt is dead` → `hagodaemon signal 6` → MTK 看门狗循环重启，恢复时务必按上表设置。

## 说明与许可

- `files/` 中的二进制来自 Sony 原厂固件、Wampy（unknown321）以及本机编译的歌词 hook 库，本仓库仅作个人设备配置备份与技术记录，不含上游源码，不主张任何第三方二进制的著作权。
- `tools/adb.exe` 来自 Android SDK platform-tools，遵循 Apache 2.0，许可文本见 `tools/NOTICE.txt`。
