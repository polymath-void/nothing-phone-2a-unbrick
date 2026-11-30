#!/usr/bin/env bash
# ==============================================================================
# Internal Storage (/sdcard) Auto-Resuming Backup Script
# Filters Android junk caches and handles FAT32 4GB limits automatically.
# ==============================================================================
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/config.sh"

echo "============================================================"
echo " Starting Storage Backup (/sdcard) (Resume-Supported)"
echo " Source:      $PHONE_HOST:/data/media/0/"
echo " Destination: $SDCARD_BACKUP_DIR/"
echo " Mode:        Root rsync + Cache Exclusions (USB Optimized)"
echo "============================================================"

mkdir -p "$SDCARD_BACKUP_DIR"

# Check if destination filesystem is FAT32 (which limits files to 4GB)
DEST_FS=$(stat -f -c %T "$SDCARD_BACKUP_DIR" 2>/dev/null || echo "unknown")
echo "[*] Destination filesystem type: $DEST_FS"

EXCLUDES=(
    "--exclude=Android/data"
    "--exclude=Android/obb"
    "--exclude=.thumbnails"
    "--exclude=.thumbnails/"
    "--exclude=.trash"
    "--exclude=.trash/"
    "--exclude=.recycle"
    "--exclude=.recycle/"
    "--exclude=.nomedia"
    "--exclude=.transforms"
    "--exclude=.transforms/"
    "--exclude=.picker_transcoded"
    "--exclude=.picker_transcoded/"
)

# Acquire Android kernel wake lock to keep Wi-Fi, USB and CPU active
acquire_wakelock() {
    ssh -p "$PHONE_PORT" -i "$SSH_KEY" "$PHONE_USER@$PHONE_HOST" "su -c 'echo storage_backup > /sys/power/wake_lock 2>/dev/null || true'" >/dev/null 2>&1 || true
}

release_wakelock() {
    ssh -p "$PHONE_PORT" -i "$SSH_KEY" "$PHONE_USER@$PHONE_HOST" "su -c 'echo storage_backup > /sys/power/wake_unlock 2>/dev/null || true'" >/dev/null 2>&1 || true
}

acquire_wakelock
trap release_wakelock EXIT INT TERM

# If destination is FAT32/msdos, exclude files > 4GB from main pass and store on ext4
LARGE_FILE_FALLBACK="$BACKUP_ROOT_EXT4/sdcard_large_files"
FS_SPECIFIC_FLAGS=""
MAIN_PASS_EXCLUDES=("${EXCLUDES[@]}")

if [ "$DEST_FS" = "msdos" ] || [ "$DEST_FS" = "vfat" ]; then
    echo "[!] Warning: Destination is FAT32 (4GB max file size limit)."
    echo "    Files larger than 3.8GB will be backed up directly to: $LARGE_FILE_FALLBACK/"
    echo "    Applying FAT32 compatibility flags (--no-perms --no-owner --no-group --modify-window=2 --omit-dir-times --no-links --no-hard-links)"
    mkdir -p "$LARGE_FILE_FALLBACK"
    MAIN_PASS_EXCLUDES+=("--max-size=3800m")
    FS_SPECIFIC_FLAGS="--no-perms --no-owner --no-group --modify-window=2 --omit-dir-times --no-links --no-hard-links"
fi

MAX_RETRIES=10
RETRY_COUNT=0

while [ $RETRY_COUNT -lt $MAX_RETRIES ]; do
    echo "[+] Running storage rsync (Attempt $((RETRY_COUNT+1))/$MAX_RETRIES)..."
    
    set +e
    rsync $RSYNC_RESUME_FLAGS $FS_SPECIFIC_FLAGS \
        -e "$RSYNC_SSH" \
        --rsync-path="su -c $REMOTE_RSYNC" \
        "${MAIN_PASS_EXCLUDES[@]}" \
        "$PHONE_USER@$PHONE_HOST:/data/media/0/" \
        "$SDCARD_BACKUP_DIR/"
    EXIT_CODE=$?
    set -e

    if [ $EXIT_CODE -eq 0 ] || [ $EXIT_CODE -eq 24 ]; then
        echo "[+] Main storage backup completed successfully!"
        break
    elif [ $EXIT_CODE -eq 20 ] || [ $EXIT_CODE -eq 12 ] || [ $EXIT_CODE -eq 30 ] || [ $EXIT_CODE -eq 35 ] || [ $EXIT_CODE -eq 255 ] || [ $EXIT_CODE -eq 23 ]; then
        echo "[!] Connection interrupted or partial transfer (Exit code $EXIT_CODE). Resuming in 5s..."
        acquire_wakelock
        RETRY_COUNT=$((RETRY_COUNT+1))
        sleep 5
    else
        echo "[-] Rsync exited with unhandled error code $EXIT_CODE."
        exit $EXIT_CODE
    fi
done

# If FAT32 was used, handle the > 3.8GB files specifically to ext4
if [ "$DEST_FS" = "msdos" ] || [ "$DEST_FS" = "vfat" ]; then
    echo "[+] Checking for large files (> 3.8GB) to backup to ext4 storage..."
    rsync $RSYNC_RESUME_FLAGS \
        -e "$RSYNC_SSH" \
        --rsync-path="su -c $REMOTE_RSYNC" \
        --min-size=3800m \
        "${EXCLUDES[@]}" \
        "$PHONE_USER@$PHONE_HOST:/data/media/0/" \
        "$LARGE_FILE_FALLBACK/" || true
fi

echo "[+] Internal storage (/sdcard) backup phase completed."
