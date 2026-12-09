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

LOG_DIR="$BASE_DIR/BlueWolf_Logs_${TS}"
mkdir -p "$LOG_DIR/pstore"

echo "[BlueWolf] Collecting dmesg..."
dmesg > "$LOG_DIR/dmesg.log" 2>&1

echo "[BlueWolf] Collecting pstore / console-ramoops..."
if [ -d "/sys/fs/pstore" ]; then
    cp -a /sys/fs/pstore/* "$LOG_DIR/pstore/" 2>/dev/null
fi
if [ -f "/proc/last_kmsg" ]; then
    cp -f /proc/last_kmsg "$LOG_DIR/last_kmsg.log" 2>/dev/null
fi

echo "[BlueWolf] Collecting recovery.log..."
if [ -f "/tmp/recovery.log" ]; then
    cp -f /tmp/recovery.log "$LOG_DIR/recovery.log" 2>/dev/null
fi

if command -v logcat >/dev/null 2>&1; then
    logcat -d -t 2000 > "$LOG_DIR/logcat.log" 2>/dev/null
fi

getprop > "$LOG_DIR/props.txt" 2>&1
mount > "$LOG_DIR/mounts.txt" 2>&1
df -h > "$LOG_DIR/df.txt" 2>&1
ls -la /dev/block/by-name/ > "$LOG_DIR/partitions.txt" 2>&1

if command -v zip >/dev/null 2>&1; then
    ZIP_OUT="$BASE_DIR/BlueWolf_Logs_${TS}.zip"
    (cd "$BASE_DIR" && zip -r "$ZIP_OUT" "BlueWolf_Logs_${TS}" >/dev/null)
    echo "[BlueWolf] Logs archived: $ZIP_OUT"
fi

sync
echo "[BlueWolf] Logs saved in $LOG_DIR"
