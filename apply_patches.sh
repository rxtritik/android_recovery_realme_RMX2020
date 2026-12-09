#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
TWRP_ROOT="${1:-$(cd "$SCRIPT_DIR/../../.." && pwd)}"
REC_DIR="$TWRP_ROOT/bootable/recovery"
PATCH_FILE="$SCRIPT_DIR/patches/bluewolf-recovery-v1.0.patch"

if [ ! -d "$REC_DIR/.git" ]; then
    echo "Error: bootable/recovery git repo not found at $REC_DIR"
    exit 1
fi

if [ ! -f "$PATCH_FILE" ]; then
    echo "Error: patch file not found at $PATCH_FILE"
    exit 1
fi

if git -C "$REC_DIR" apply --reverse --check "$PATCH_FILE" >/dev/null 2>&1; then
    echo "BlueWolf patch is already applied in $REC_DIR"
    exit 0
fi

git -C "$REC_DIR" apply --check "$PATCH_FILE"
git -C "$REC_DIR" apply "$PATCH_FILE"
echo "Applied BlueWolf Recovery v1.0 patch successfully to $REC_DIR"
