#!/system/bin/sh
TS=$(date +%Y%m%d_%H%M%S)
OUT_DIR="/sdcard/BlueWolf/backups"
mkdir -p "$OUT_DIR" 2>/dev/null
if [ ! -w "$OUT_DIR" ]; then
    OUT_DIR="/tmp/BlueWolf"
    mkdir -p "$OUT_DIR"
fi

LK_DEV="/dev/block/by-name/lk"
if [ ! -e "$LK_DEV" ]; then
    LK_DEV="/dev/block/platform/bootdevice/by-name/lk"
fi
if [ ! -e "$LK_DEV" ]; then
    echo "[ERROR] LK partition not found"
    exit 1
fi

WORK="/tmp/lk_work"
rm -rf "$WORK"
mkdir -p "$WORK"
echo "[BlueWolf] Dumping LK partition from $LK_DEV..."
dd if="$LK_DEV" of="$WORK/lk_orig.img" bs=4096 2>/dev/null || exit 1
cp "$WORK/lk_orig.img" "$OUT_DIR/lk_backup_${TS}.img"
echo "[BlueWolf] Backup saved: $OUT_DIR/lk_backup_${TS}.img"

cp "$WORK/lk_orig.img" "$WORK/lk_patched.img"
PATCHED=0

if command -v python3 >/dev/null 2>&1 && PYTHONPATH=/sbin python3 -c "import liblk" >/dev/null 2>&1; then
    echo "[BlueWolf] Running R0rt1z2 lkpatcher.py..."
    if PYTHONPATH=/sbin python3 /sbin/lkpatcher.py "$WORK/lk_orig.img" -o "$WORK/lk_patched.img"; then
        PATCHED=1
    fi
fi

if [ "$PATCHED" -eq 0 ]; then
    if ! command -v magiskboot >/dev/null 2>&1; then
        echo "[ERROR] magiskboot not found"
        exit 1
    fi
    echo "[BlueWolf] Applying R0rt1z2 LK patches via magiskboot hexpatch..."
    apply_hp() {
        if magiskboot hexpatch "$WORK/lk_patched.img" "$1" "$2" 2>/dev/null; then
            echo "[BlueWolf] Applied $3 patch"
            PATCHED=$((PATCHED + 1))
        fi
    }
    apply_hp "2de9f04fadf5ac5d" "00207047adf5ac5d" "fastboot-1"
    apply_hp "f0b5adf5925d" "00207047925d" "fastboot-2"
    apply_hp "30b583b002ab0022" "0020704702ab0022" "dm_verity-1"
    apply_hp "022800d0704738b53224e0f7" "00207047704738b53224e0f7" "dm_verity-2"
    apply_hp "08b50a4b7b441b681b68022b" "002070477b441b681b68022b" "orange_state-1"
    apply_hp "08b50e4b7b441b681b68022b" "002070477b441b681b68022b" "orange_state-2"
    apply_hp "f0b5002489b0" "0020704789b0" "red_state"
fi

if [ "$PATCHED" -eq 0 ]; then
    echo "[WARN] No matching LK signatures found; partition left unmodified."
    rm -rf "$WORK"
    exit 0
fi

echo "[BlueWolf] Flashing patched LK image to $LK_DEV..."
dd if="$WORK/lk_patched.img" of="$LK_DEV" bs=4096 2>/dev/null || exit 1
if [ -e "/dev/block/by-name/lk2" ]; then
    cp "$WORK/lk_patched.img" "$WORK/lk2_check.img" >/dev/null 2>&1
    dd if="$WORK/lk_patched.img" of="/dev/block/by-name/lk2" bs=4096 2>/dev/null
    echo "[BlueWolf] Synced patched LK to lk2"
fi
sync
rm -rf "$WORK"
echo "[BlueWolf] LK patching complete!"
