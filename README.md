BlueWolf Recovery v1.0 — Realme C3 / Narzo 10A (RMX2020)
================================================================

Device Specifications
---------------------

Basic   | Spec Sheet
-------:|:-------------------------
CPU     | Octa-core (2x2.0 GHz Cortex-A75 & 6x1.7 GHz Cortex-A55)
Chipset | MediaTek Helio G70 (MT6768, 12 nm)
GPU     | Mali-G52 2EEMC2
Memory  | 3/4 GB
Storage | 32/64 GB (eMMC)
Display | 720 x 1560 pixels, 6.50" IPS LCD, 20:9
Battery | Li-Po 5000 mAh

What Is Included in This Repo
-----------------------------

1. Device Tree (`BoardConfig.mk`, `twrp_RMX2020.mk`, `recovery/root/system/etc/twrp.flags`):
   - `backup=1` enabled for `nvram`, `nvdata`, `nvcfg`, `protect1`, `protect2`, `proinfo`, `persist`, `seccfg`, `lk`, `lk2`, `md1img`, `dtbo`, and `vbmeta`
   - `TW_INCLUDE_REPACKTOOLS`, `TW_INCLUDE_RESETPROP`, `TW_INCLUDE_LIBRESETPROP`, `TW_INCLUDE_NTFS_3G`, vibrator, and flashlight flags enabled
2. Bundled Toolkit (`recovery/root/sbin/`):
   - `lkpatcher/`, `lkpatcher.py`, `patches.json`, `lkpatch.sh`: R0rt1z2 LK Patcher + recovery wrapper
   - `backup_imei.sh`: Dumps IMEI/NVRAM partitions and generates a flashable restore zip in `/sdcard/BlueWolf/`
   - `patch_vbmeta.sh`: Backs up and disables AVB (`flags=3`) on `vbmeta`, `vbmeta_system`, and `vbmeta_vendor`
   - `disable_verity.sh`: Disables AVB on `vbmeta` and strips `avb`/`verify` flags from `boot`
   - `root_mgr.sh`: KernelSU / Magisk module backup/cleaner and boot inspector/patcher
   - `grab_logs.sh`: Collects `dmesg`, `/sys/fs/pstore`, `recovery.log`, `logcat`, and props into `/sdcard/BlueWolf/`
3. Recovery Source Patch (`patches/bluewolf-recovery-v1.0.patch`):
   - Binary-safe `git diff --binary` patch for `bootable/recovery` containing:
     - `variables.h` and `gui/theme/common/languages/en.xml` rebrand to `BlueWolf Recovery v1.0`
     - Pure OLED `#000000` background + `#00D4FF` cyan accents in `splash.xml` and `ui.xml`
     - Custom PNG graphics (`splashlogo.png`, `splashteamwin.png`, `logo.png`, rounded buttons, `toolkit_card.png`)
4. Patch Helper (`apply_patches.sh`):
   - Automatically checks and applies `patches/bluewolf-recovery-v1.0.patch` to `bootable/recovery`.

Easy Step-by-Step Guide (Sync TWRP -> Apply Patch -> Build)
-----------------------------------------------------------

### Step 1: Sync TWRP 12.1

Run inside a `tmux` session on your build server:

```bash
mkdir -p ~/bluewolf
cd ~/bluewolf
repo init --depth=1 -u https://github.com/minimal-manifest-twrp/platform_manifest_twrp_aosp.git -b twrp-12.1
repo sync -c -j$(nproc) --force-sync --no-clone-bundle --no-tags
```

### Step 2: Clone This Private Device Tree

```bash
mkdir -p ~/bluewolf/device/realme
git clone https://github.com/rxtritik/android_recovery_realme_RMX2020.git -b twrp-12.1-rui2 ~/bluewolf/device/realme/RMX2020
```

### Step 3: Apply the BlueWolf Patch to `bootable/recovery`

From `~/bluewolf`, run the helper script:

```bash
cd ~/bluewolf
bash device/realme/RMX2020/apply_patches.sh
```

Or apply manually with `git`:

```bash
git -C ~/bluewolf/bootable/recovery apply ~/bluewolf/device/realme/RMX2020/patches/bluewolf-recovery-v1.0.patch
```

### Step 4: Build BlueWolf Recovery

```bash
cd ~/bluewolf
ulimit -n 65536
. build/envsetup.sh
lunch twrp_RMX2020-eng
mka recoveryimage
```

Finished image path:

```text
~/bluewolf/out/target/product/RMX2020/recovery.img
```

Useful Maintenance Commands
---------------------------

### Revert `bootable/recovery` Back to Stock TWRP

```bash
git -C ~/bluewolf/bootable/recovery apply --reverse ~/bluewolf/device/realme/RMX2020/patches/bluewolf-recovery-v1.0.patch
git -C ~/bluewolf/bootable/recovery clean -fd gui/theme/portrait_hdpi/images/
```

### Update the Patch After Editing `bootable/recovery`

```bash
git -C ~/bluewolf/bootable/recovery add -N gui/theme/portrait_hdpi/images/
git -C ~/bluewolf/bootable/recovery diff --binary > ~/bluewolf/device/realme/RMX2020/patches/bluewolf-recovery-v1.0.patch
cd ~/bluewolf/device/realme/RMX2020
git add patches/bluewolf-recovery-v1.0.patch
git commit -m "Update BlueWolf recovery patch"
git push
```
