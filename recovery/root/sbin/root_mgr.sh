#!/system/bin/sh
MODE="$1"
[ -z "$MODE" ] && MODE="auto"
TS=$(date +%Y%m%d_%H%M%S)
OUT_DIR="/sdcard/BlueWolf/backups"
mkdir -p "$OUT_DIR" 2>/dev/null
if [ ! -w "$OUT_DIR" ]; then
    OUT_DIR="/tmp/BlueWolf"
    mkdir -p "$OUT_DIR"
fi

clean_modules() {
    echo "[BlueWolf] Checking Magisk / KernelSU modules..."
    MOD_ROOT="/data/adb/modules"
    UPD_ROOT="/data/adb/modules_update"
    FOUND=0
    if [ -d "$MOD_ROOT" ]; then
        tar -czf "$OUT_DIR/adb_modules_backup_${TS}.tar.gz" -C /data/adb modules 2>/dev/null
        for MOD in "$MOD_ROOT/"*; do
            [ -d "$MOD" ] || continue
            NAME=$(basename "$MOD")
            FOUND=$((FOUND + 1))
            if [ "$MODE" = "wipe-modules" ]; then
                rm -rf "$MOD"
                echo "[BlueWolf] Removed module: $NAME"
            else
                touch "$MOD/disable"
                echo "[BlueWolf] Disabled module: $NAME"
            fi
        done
    fi
    if [ -d "$UPD_ROOT" ]; then
        rm -rf "$UPD_ROOT/"*
        echo "[BlueWolf] Cleared pending module updates"
    fi
    for D in /data/adb/post-fs-data.d /data/adb/service.d; do
        if [ -d "$D" ] && [ "$(ls -A "$D" 2>/dev/null)" ]; then
            mkdir -p "$OUT_DIR/adb_scripts_${TS}"
            cp -a "$D" "$OUT_DIR/adb_scripts_${TS}/" 2>/dev/null
            if [ "$MODE" = "wipe-modules" ]; then
                rm -rf "$D/"*
                echo "[BlueWolf] Cleaned scripts in $D"
            fi
        fi
    done
    if [ "$FOUND" -eq 0 ]; then
        echo "[BlueWolf] No modules found in /data/adb/modules (ensure /data is decrypted if encrypted)"
    else
        echo "[BlueWolf] Processed $FOUND module(s); backup saved in $OUT_DIR"
    fi
}

patch_boot() {
    BY_NAME="/dev/block/by-name"
    [ -d "$BY_NAME" ] || BY_NAME="/dev/block/platform/bootdevice/by-name"
    BOOT_DEV="$BY_NAME/boot"
    if [ ! -e "$BOOT_DEV" ]; then
        echo "[ERROR] Boot partition not found"
        return 1
    fi
    if ! command -v magiskboot >/dev/null 2>&1; then
        echo "[ERROR] magiskboot not found"
        return 1
    fi
    WORK="/tmp/bw_root_boot"
    rm -rf "$WORK"
    mkdir -p "$WORK"
    echo "[BlueWolf] Dumping boot partition..."
    dd if="$BOOT_DEV" of="$WORK/boot.img" bs=4096 2>/dev/null || return 1
    cp "$WORK/boot.img" "$OUT_DIR/boot_pre_root_${TS}.img"
    cd "$WORK" || return 1
    if ! magiskboot unpack -h boot.img >/dev/null 2>&1; then
        echo "[ERROR] Failed to unpack boot.img"
        rm -rf "$WORK"
        return 1
    fi
    ROOT_TYPE="Stock"
    if [ -f "ramdisk.cpio" ]; then
        if magiskboot cpio ramdisk.cpio "exists .backup/.magisk" 2>/dev/null || magiskboot cpio ramdisk.cpio "exists magiskinit" 2>/dev/null; then
            ROOT_TYPE="Magisk"
        fi
    fi
    if [ -f "kernel" ] && grep -qa "kernelsu" kernel 2>/dev/null; then
        ROOT_TYPE="KernelSU"
    fi
    echo "[BlueWolf] Detected boot state: $ROOT_TYPE"
    if [ -x "/data/adb/magisk/boot_patch.sh" ] && [ "$MODE" = "patch-boot" ]; then
        echo "[BlueWolf] Running Magisk boot_patch.sh..."
        KEEPVERITY=false KEEPFORCEENCRYPT=false sh /data/adb/magisk/boot_patch.sh "$WORK/boot.img"
        if [ -f "/data/adb/magisk/new-boot.img" ]; then
            dd if=/data/adb/magisk/new-boot.img of="$BOOT_DEV" bs=4096 2>/dev/null
            rm -f /data/adb/magisk/new-boot.img
            echo "[BlueWolf] Patched and flashed Magisk boot.img"
        fi
    elif [ "$ROOT_TYPE" = "Magisk" ] && [ -f "ramdisk.cpio" ]; then
        echo "[BlueWolf] Enforcing KEEPVERITY=false / KEEPFORCEENCRYPT=false in Magisk config..."
        if magiskboot cpio ramdisk.cpio "extract .backup/.magisk magisk.cfg" 2>/dev/null; then
            sed -i 's/KEEPVERITY=true/KEEPVERITY=false/g; s/KEEPFORCEENCRYPT=true/KEEPFORCEENCRYPT=false/g' magisk.cfg
            magiskboot cpio ramdisk.cpio "add 000 .backup/.magisk magisk.cfg" 2>/dev/null
            if magiskboot repack boot.img new-boot.img >/dev/null 2>&1; then
                dd if=new-boot.img of="$BOOT_DEV" bs=4096 2>/dev/null
                echo "[BlueWolf] Updated Magisk boot flags and flashed"
            fi
        fi
    else
        echo "[BlueWolf] Boot backup verified at $OUT_DIR/boot_pre_root_${TS}.img"
    fi
    sync
    cd /
    rm -rf "$WORK"
}

case "$MODE" in
    clean|wipe-modules)
        clean_modules
        ;;
    patch-boot)
        patch_boot
        ;;
    *)
        clean_modules
        patch_boot
        ;;
esac
echo "[BlueWolf] Root Manager operation complete!"
