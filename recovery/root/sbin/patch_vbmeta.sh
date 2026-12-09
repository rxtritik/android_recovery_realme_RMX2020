#!/system/bin/sh
TS=$(date +%Y%m%d_%H%M%S)
OUT_DIR="/sdcard/BlueWolf/backups"
mkdir -p "$OUT_DIR" 2>/dev/null
if [ ! -w "$OUT_DIR" ]; then
    OUT_DIR="/tmp/BlueWolf"
    mkdir -p "$OUT_DIR"
fi

BY_NAME="/dev/block/by-name"
if [ ! -d "$BY_NAME" ]; then
    BY_NAME="/dev/block/platform/bootdevice/by-name"
fi

WORK="/tmp/vbmeta_work"
rm -rf "$WORK"
mkdir -p "$WORK"

PATCHED=0
for PART in vbmeta vbmeta_system vbmeta_vendor; do
    DEV="$BY_NAME/$PART"
    if [ ! -e "$DEV" ]; then
        continue
    fi
    IMG="$WORK/${PART}.img"
    dd if="$DEV" of="$IMG" bs=4096 2>/dev/null || continue
    cp "$IMG" "$OUT_DIR/${PART}_backup_${TS}.img"
    MAGIC=$(dd if="$IMG" bs=1 count=4 2>/dev/null)
    if [ "$MAGIC" = "AVB0" ]; then
        printf '\003' | dd of="$IMG" bs=1 seek=123 count=1 conv=notrunc 2>/dev/null
        dd if="$IMG" of="$DEV" bs=4096 2>/dev/null
        echo "[BlueWolf] Patched $PART (AVB flags=3: dm-verity & verification disabled)"
        PATCHED=$((PATCHED + 1))
    else
        echo "[WARN] $PART does not have AVB0 header, skipped"
    fi
done

sync
rm -rf "$WORK"
if [ "$PATCHED" -eq 0 ]; then
    echo "[ERROR] No vbmeta partitions were patched"
    exit 1
fi
echo "[BlueWolf] VBMeta patching complete! Backups in $OUT_DIR"
