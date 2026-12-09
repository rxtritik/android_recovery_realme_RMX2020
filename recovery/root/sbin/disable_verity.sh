#!/system/bin/sh
TS=$(date +%Y%m%d_%H%M%S)
OUT_DIR="/sdcard/BlueWolf/backups"
mkdir -p "$OUT_DIR" 2>/dev/null
if [ ! -w "$OUT_DIR" ]; then
    OUT_DIR="/tmp/BlueWolf"
    mkdir -p "$OUT_DIR"
fi

echo "[BlueWolf] Step 1/2: Disabling AVB verification on vbmeta partitions..."
/sbin/patch_vbmeta.sh

BY_NAME="/dev/block/by-name"
if [ ! -d "$BY_NAME" ]; then
    BY_NAME="/dev/block/platform/bootdevice/by-name"
fi

BOOT_DEV="$BY_NAME/boot"
if [ ! -e "$BOOT_DEV" ]; then
    echo "[WARN] Boot partition not found, skipping boot fstab check"
    exit 0
fi

if ! command -v magiskboot >/dev/null 2>&1; then
    echo "[WARN] magiskboot unavailable, vbmeta disabled only"
    exit 0
fi

WORK="/tmp/dv_boot"
rm -rf "$WORK"
mkdir -p "$WORK"
echo "[BlueWolf] Step 2/2: Inspecting boot image for verity flags..."
dd if="$BOOT_DEV" of="$WORK/boot.img" bs=4096 2>/dev/null || exit 1
cp "$WORK/boot.img" "$OUT_DIR/boot_backup_${TS}.img"

cd "$WORK" || exit 1
if ! magiskboot unpack -h boot.img >/dev/null 2>&1; then
    echo "[WARN] Could not unpack boot.img, leaving boot unmodified"
    rm -rf "$WORK"
    exit 0
fi

MODIFIED=0
if [ -f "header" ] && grep -q "veritymode=enforcing" header; then
    sed -i 's/androidboot\.veritymode=enforcing/androidboot.veritymode=disabled/g' header
    MODIFIED=1
    echo "[BlueWolf] Updated boot cmdline veritymode=disabled"
fi

if [ -f "ramdisk.cpio" ]; then
    mkdir -p "$WORK/rd"
    if (cd "$WORK/rd" && cpio -idmu < "../ramdisk.cpio" >/dev/null 2>&1); then
        for FSTAB in "$WORK/rd/"*fstab* "$WORK/rd/system/etc/"*fstab* "$WORK/rd/vendor/etc/"*fstab*; do
            [ -f "$FSTAB" ] || continue
            if grep -qE ',avb|,verify|support_scfs|verifyatboot' "$FSTAB"; then
                sed -i -E 's/,avb(=[^,]*)?//g; s/,verifyatboot//g; s/,verify(=[^,]*)?//g' "$FSTAB"
                MODIFIED=1
                echo "[BlueWolf] Stripped avb/verify flags from $(basename "$FSTAB")"
            fi
        done
        if [ "$MODIFIED" -eq 1 ]; then
            (cd "$WORK/rd" && find . | cpio -H newc -o > "../ramdisk.cpio" 2>/dev/null)
        fi
    fi
fi

if [ "$MODIFIED" -eq 1 ]; then
    if magiskboot repack boot.img new-boot.img >/dev/null 2>&1; then
        dd if=new-boot.img of="$BOOT_DEV" bs=4096 2>/dev/null
        echo "[BlueWolf] Repacked and flashed boot image"
    else
        echo "[WARN] Boot repack failed; original boot preserved"
    fi
else
    echo "[BlueWolf] No verity flags found in boot ramdisk/cmdline"
fi

sync
cd /
rm -rf "$WORK"
echo "[BlueWolf] Disable dm-verity complete!"
