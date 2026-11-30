#!/usr/bin/env bash
# ==============================================================================
# One-Click Restore Script
# Restores Termux environment and Storage data to a freshly installed Custom ROM.
# ==============================================================================
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/config.sh"

echo "============================================================"
echo " Starting Post-Flash Restoration Pipeline"
echo " Target Phone: $PHONE_HOST"
echo "============================================================"

# Verify connection
if ! ssh -p "$PHONE_PORT" -i "$SSH_KEY" -o ConnectTimeout=5 "$PHONE_USER@$PHONE_HOST" "echo OK" >/dev/null 2>&1; then
    echo "[-] Cannot connect to $PHONE_HOST! Make sure Termux SSH is running on your new ROM."
    exit 1
fi

# Detect new Termux UID (might be different on a clean install)
REMOTE_UID=$(ssh -p "$PHONE_PORT" -i "$SSH_KEY" "$PHONE_USER@$PHONE_HOST" "id -u")
REMOTE_GID=$(ssh -p "$PHONE_PORT" -i "$SSH_KEY" "$PHONE_USER@$PHONE_HOST" "id -g")
echo "[+] Detected remote Termux UID:GID = $REMOTE_UID:$REMOTE_GID"

# 1. Restore Termux Home
if [ -d "$TERMUX_BACKUP_DIR" ] && [ "$(ls -A "$TERMUX_BACKUP_DIR")" ]; then
    echo ""
    echo ">>> [STAGE 1/2] Restoring Termux Environment <<<"
    rsync $RSYNC_RESUME_FLAGS \
        -e "$RSYNC_SSH" \
        --rsync-path="su -c $REMOTE_RSYNC" \
        "$TERMUX_BACKUP_DIR/" \
        "$PHONE_USER@$PHONE_HOST:/data/data/com.termux/files/home/"
    
    # Fix ownership to new UID
    echo "[+] Fixing permissions on Termux home..."
    ssh -p "$PHONE_PORT" -i "$SSH_KEY" "$PHONE_USER@$PHONE_HOST" \
        "su -c 'chown -R $REMOTE_UID:$REMOTE_GID /data/data/com.termux/files/home && chmod 700 /data/data/com.termux/files/home'"
fi

# 2. Restore Storage (/sdcard)
if [ -d "$SDCARD_BACKUP_DIR" ] && [ "$(ls -A "$SDCARD_BACKUP_DIR")" ]; then
    echo ""
    echo ">>> [STAGE 2/2] Restoring Storage (/sdcard) <<<"
    rsync $RSYNC_RESUME_FLAGS \
        -e "$RSYNC_SSH" \
        --rsync-path="su -c $REMOTE_RSYNC" \
        "$SDCARD_BACKUP_DIR/" \
        "$PHONE_USER@$PHONE_HOST:/data/media/0/"
    
    # Restore any large files if they were segregated
    if [ -d "$BACKUP_ROOT_EXT4/sdcard_large_files" ] && [ "$(ls -A "$BACKUP_ROOT_EXT4/sdcard_large_files" 2>/dev/null)" ]; then
        echo "[+] Restoring large files (>3.8GB)..."
        rsync $RSYNC_RESUME_FLAGS \
            -e "$RSYNC_SSH" \
            --rsync-path="su -c $REMOTE_RSYNC" \
            "$BACKUP_ROOT_EXT4/sdcard_large_files/" \
            "$PHONE_USER@$PHONE_HOST:/data/media/0/"
    fi

    # Trigger Android media scanner
    echo "[+] Refreshing Android MediaStore scanner..."
    ssh -p "$PHONE_PORT" -i "$SSH_KEY" "$PHONE_USER@$PHONE_HOST" \
        "su -c 'am broadcast -a android.intent.action.MEDIA_SCANNER_SCAN_FILE -d file:///sdcard/' >/dev/null 2>&1 || true"
fi

echo ""
echo "============================================================"
echo " [SUCCESS] Restoration complete! All files and Termux repos restored."
echo "============================================================"
