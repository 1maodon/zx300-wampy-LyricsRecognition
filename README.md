# zx300-wampy-LyricsRecognition

This project provides a better adaptation and compatibility solution for running **Wampy** on the **Sony NW-ZX300 / NW-ZX300A** audio player, and improves the way Sony's stock firmware reads and recognizes lyrics.

It is a snapshot of the finalized device configuration (Wampy + lyric-recognition layer only). All stock Sony libraries keep their original hashes; lyric enhancements are injected at load time through `/system/etc/ld.so.preload`.

> **Disclaimer / Risk Notice:** Applying this snapshot requires root access and writes to `/system`. It is intended for Sony NW-ZX300 / NW-ZX300A devices at your own risk: improper permissions, an interrupted transfer, or incompatible firmware can make the device fail to boot or lose data, and may void the warranty. Always back up `/system` and `/contents` before running `scripts/install.sh`. See [LICENSE](LICENSE) for license scope and third-party notices.

---

## 1. What This Version Adds Over Stock Firmware

### Lyric recognition (core improvement)
| Stock firmware | This version |
|---|---|
| Only reads external `.lrc` sidecar files with the same name as the audio file | Reads **embedded lyrics** inside audio files (MP3 `USLT`, FLAC `LYRICS` / encapsulated tags) through the preload hook |
| No virtual lyric file generation | Generates **virtual `.lrc`** entries on the fly (`VDIR_ON`), so Sony's own lyric UI can consume embedded lyrics |
| Coarse lyric timing / limited timestamp parsing | **Millisecond-precision** lyric parsing and synchronization (`zx300_lyric_patch stage12g`) |

The hook is implemented in `/system/lib/libzx300_lyric.so`, appended as a second line to `/system/etc/ld.so.preload` right after Sony's existing `/lib/libc_stubs.so`. No stock Sony library is patched, so firmware integrity and straightforward rollback are preserved.

### Wampy adaptation and compatibility
- **Orientation and window position**: an orientation-selector `/system/vendor/unknown321/bin/wampy` chooses between `wampy.left` (stock left-facing layout) and `wampy.rot` (180°-rotated right-facing layout) from `windowoffset` in `config.ini`. The final profile uses `windowoffset = 3` → `wampy.rot`; the "center" option is removed from the UI.
- **Chinese localization**: 13 gettext locale catalogs (`de`, `en`, `es`, `fr`, `it`, `ja`, `ko`, `pl`, `pt_BR`, `ru`, `vi`, `zh_CN`, `zh_TW`) plus a Chinese font (`font.ttf`), with `language = zh_CN` and `activeskin = cassette`, `bigcover = 1` as defaults.
- **Configuration protection / anti-reset anchor**: a read-only golden copy (`wampy.cfg.user`), a dynamic backup (`config.ini.user`), and a background watchdog detect empty, truncated, or factory-reset `config.ini`, restore user settings, sync the anchor, and relaunch Wampy if it exits — preventing MTK `hang_detect` watchdog reboots.
- **USB switching tolerance**: startup waits for `/contents/MUSIC` and for `sys.usb.state = adb` to stabilize before launching Wampy, avoiding Qt/QML crashes while Sony switches between USB modes.
- **Preserved stock components**: original `HgrmMediaPlayerApp`, `appcfg`, `mtkbt`, `libbtdrv.so`, `libqeglfs.so`, and `/lib/libc_stubs.so` are kept intact with their correct permissions.

---

## 2. Referenced Projects and Components

- **[Wampy](https://github.com/unknown321/wampy)** by unknown321 — the third-party player UI for Sony Walkman devices. This build packages and adapts its `wampy.left` / `wampy.rot` binaries, gettext `.mo` localization system, cassette and Winamp skins, and configuration format; the orientation selector and anchor watchdog wrap Wampy without modifying its upstream source.
- **Sony NW-ZX300 / ZX300A stock firmware (V2.02)** — supplies `HgrmMediaPlayerApp`, `mtkbt`, `libbtdrv.so`, `libqeglfs.so`, and the stock `/lib/libc_stubs.so`. The preload mechanism of Sony's dynamic linker is used to attach `libzx300_lyric.so` without altering any stock library bytes.
- **zx300-local-tools** (companion offline tool) — the embedded-lyric extraction and LRC generation approach informed the lyric-recognition behavior; the Python tool itself is not bundled here.
- **Android SDK Platform Tools (`adb`)** — `tools/adb.exe`, `AdbWinApi.dll`, `AdbWinUsbApi.dll` are bundled for applying and verifying the configuration. Licensed under Apache 2.0; see `tools/NOTICE.txt`.

This snapshot does **not** include code from Remix, wiliwili, or the Cinder Wi-Fi mods.

---

## 3. Frequently Asked Questions

**Q: Which devices and firmware does this support?**
A: Sony NW-ZX300 / NW-ZX300A (model ID `0x23000004`), firmware V2.02, ARM32 hard-float, with root access via ADB. Other Walkman models and firmware versions are unverified.

**Q: Does it modify or break stock Sony system libraries?**
A: No Sony library is patched. Only `/system/etc/ld.so.preload` gains one extra line (`/system/lib/libzx300_lyric.so`), plus the Wampy and configuration files listed in `manifest/`. To return to stock lyrics, restore `ld.so.preload` to the single line `/lib/libc_stubs.so` and remove `libzx300_lyric.so`.

**Q: Why must the device be in MTP/ADB mode?**
A: Switching USB to Mass Storage (MSC) disconnects ADB. Make sure `sys.sony.config` returns `adb` and `/contents` is mounted before running `scripts/install.sh` or `scripts/verify.sh`.

**Q: How do I apply or check this configuration?**
A: From the repository root: `sh scripts/verify.sh` (read-only check), `sh scripts/install.sh` (push all 51 files, set permissions, verify SHA-256, remount `/system` read-only), then `tools/adb.exe reboot` if needed. A prebuilt Windows `adb.exe` is included; alternatively set `ADB=/path/to/adb`.

**Q: Embedded or millisecond lyrics are not showing. What should I check?**
A: Confirm `/system/etc/ld.so.preload` has both lines, that `libzx300_lyric.so` appears in `/proc/<pid>/maps` for `HgrmMediaPlayerApp`, and that `/tmp/zx300_hook.log` contains `LOADED zx300_lyric_patch stage12g` and `VDIR_ON`. Also check that the audio file actually carries embedded lyric tags or has a matching `.lrc` sidecar.

**Q: My settings reset or the orientation flipped after a reboot.**
A: The anchor watchdog normally repairs this. Inspect `/tmp/wampy_sel.log` for `[restore-from-anchor]`, `[update-anchor]`, and `[exec:3]`, and verify `config.ini.user` matches `/system/vendor/unknown321/bin/wampy.cfg.user`. `windowoffset = 3` selects the 180° rotated layout; `1` selects the left-facing layout.

**Q: The device keeps rebooting every ~20 seconds after restoring files.**
A: This is caused by non-executable permissions on `/system/bin/mtkbt` or `/system/vendor/sony/bin/HgrmMediaPlayerApp` (bluetooth daemon dies → `hagodaemon signal 6` → MTK watchdog). Required modes: `755` for `mtkbt`, `HgrmMediaPlayerApp`, `wampy`, `wampy.left`, `wampy.rot`; `600` for `wampy.cfg.user`; `644` for all other files. `scripts/install.sh` applies these automatically, and they are listed in `manifest/FILE_PERMISSIONS`.

**Q: Are Wi-Fi, cloud music, or wiliwili included?**
A: No — this snapshot does not bundle those plugins. It can, however, be installed on a device that already has the Wi-Fi, cloud-music, or wiliwili mods applied; the two sets are compatible. Since both may touch `/system`, including `/system/etc/ld.so.preload`, Wampy configuration/launch scripts, and file permissions, review the file lists and modify or judge any conflicting entries yourself before applying, and keep a backup so you can roll back if needed.

**Q: How do I revert to stock firmware or stock lyric behavior?**
A: To disable only the lyric enhancement while keeping Wampy, restore `/system/etc/ld.so.preload` to Sony's original single line, remove `libzx300_lyric.so`, and reboot:

```sh
tools/adb.exe shell "mount -o remount,rw /system && echo '/lib/libc_stubs.so' > /system/etc/ld.so.preload && rm -f /system/lib/libzx300_lyric.so && mount -o remount,ro /system"
tools/adb.exe reboot
```

To return fully to stock, restore your pre-install backup of `/system` and `/contents`, or reflash the official Sony V2.02 firmware. Afterwards verify that `/system/bin/mtkbt` and `/system/vendor/sony/bin/HgrmMediaPlayerApp` are mode `755` — if they are not, the MTK watchdog will reboot the device roughly every 20 seconds. The complete permission baseline is in `manifest/FILE_PERMISSIONS`.
