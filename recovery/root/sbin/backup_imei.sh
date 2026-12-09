#!/system/bin/sh
TS=$(date +%Y%m%d_%H%M%S)
BASE_DIR="/sdcard/BlueWolf"
mkdir -p "$BASE_DIR" 2>/dev/null
if [ ! -w "$BASE_DIR" ]; then
    if [ -d "/data/media/0" ] && [ -w "/data/media/0" ]; then
        BASE_DIR="/data/media/0/BlueWolf"
    else
        BASE_DIR="/tmp/BlueWolf"
    fi
    mkdir -p "$BASE_DIR"
fi

STAGE="/tmp/bluewolf_imei_stage"
rm -rf "$STAGE"
mkdir -p "$STAGE/images" "$STAGE/META-INF/com/google/android"

BY_NAME="/dev/block/by-name"
if [ ! -d "$BY_NAME" ]; then
    BY_NAME="/dev/block/platform/bootdevice/by-name"
fi

PARTS="nvram nvdata nvcfg protect1 protect2 proinfo persist seccfg"
COUNT=0
for PART in $PARTS; do
    SRC="$BY_NAME/$PART"
    if [ -e "$SRC" ]; then
        echo "[BlueWolf] Dumping $PART..."
        if dd if="$SRC" of="$STAGE/images/${PART}.img" bs=4096 2>/dev/null; then
            COUNT=$((COUNT + 1))
        else
            echo "[WARN] Failed to dump $PART"
            rm -f "$STAGE/images/${PART}.img"
        fi
    else
        echo "[WARN] Partition $PART not found, skipping"
    fi
done

if [ "$COUNT" -eq 0 ]; then
    echo "[ERROR] No IMEI/NVRAM partitions dumped!"
    rm -rf "$STAGE"
    exit 1
fi

(cd "$STAGE/images" && sha256sum *.img > "$STAGE/sha256sums.txt" 2>/dev/null)

RAW_DIR="$BASE_DIR/IMEI_Backup_${TS}"
mkdir -p "$RAW_DIR"
cp -f "$STAGE/images/"*.img "$RAW_DIR/"
cp -f "$STAGE/sha256sums.txt" "$RAW_DIR/" 2>/dev/null
echo "[BlueWolf] Raw partition dumps saved to $RAW_DIR"

cat <<'UBIN' > "$STAGE/META-INF/com/google/android/update-binary"
#!/sbin/sh
OUTFD=$(ps | grep -v "grep" | grep -o -E "updater(.*)" | cut -d" " -f3)
if [ -z "$OUTFD" ]; then
    OUTFD=$2
fi
ZIPFILE=$3

ui_print() {
    if [ -n "$OUTFD" ]; then
        echo "ui_print $1" > "/proc/self/fd/$OUTFD"
        echo "ui_print" > "/proc/self/fd/$OUTFD"
    else
        echo "$1"
    fi
}

ui_print "======================================"
ui_print "  BlueWolf RMX2020 IMEI/NVRAM Restore"
ui_print "======================================"

TMPDIR="/tmp/imei_restore"
rm -rf "$TMPDIR"
mkdir -p "$TMPDIR"
unzip -o "$ZIPFILE" "images/*" -d "$TMPDIR" >/dev/null 2>&1

BY_NAME="/dev/block/by-name"
if [ ! -d "$BY_NAME" ]; then
    BY_NAME="/dev/block/platform/bootdevice/by-name"
fi

for IMG in "$TMPDIR/images/"*.img; do
    [ -e "$IMG" ] || continue
    PART=$(basename "$IMG" .img)
    DST="$BY_NAME/$PART"
    if [ -e "$DST" ]; then
        ui_print "Restoring $PART..."
        dd if="$IMG" of="$DST" bs=4096 2>/dev/null
    else
        ui_print "Skipping missing partition: $PART"
    fi
done

sync
rm -rf "$TMPDIR"
ui_print "IMEI/NVRAM restore complete!"
exit 0
UBIN

echo "BlueWolf RMX2020 IMEI Restore Package" > "$STAGE/META-INF/com/google/android/updater-script"
chmod 0755 "$STAGE/META-INF/com/google/android/update-binary"

ZIP_OUT="$BASE_DIR/RMX2020_IMEI_Restore_${TS}.zip"
if command -v zip >/dev/null 2>&1; then
    (cd "$STAGE" && zip -r0 "$ZIP_OUT" META-INF images sha256sums.txt >/dev/null)
    echo "[BlueWolf] Flashable restore zip created: $ZIP_OUT"
else
    TAR_OUT="$BASE_DIR/RMX2020_IMEI_Backup_${TS}.tar.gz"
    tar -czf "$TAR_OUT" -C "$STAGE" .
    echo "[BlueWolf] Archive created: $TAR_OUT"
fi

sync
rm -rf "$STAGE"
echo "[BlueWolf] IMEI/NVRAM backup finished ($COUNT partitions)!"
