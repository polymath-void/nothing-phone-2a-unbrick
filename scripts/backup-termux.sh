#!/usr/bin/env bash
# ==============================================================================
# Termux Environment Auto-Resuming Backup Script
# Preserves Unix permissions, symlinks, dotfiles, and Git repositories.
# ==============================================================================
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/config.sh"

echo "============================================================"
echo " Starting Termux Home Backup (Resume-Supported)"
echo " Source:      $PHONE_USER@$PHONE_HOST:~/"
echo " Destination: $TERMUX_BACKUP_DIR/"
echo " Mode:        Full fidelity Root rsync (symlinks, perms, Git repos)"
echo "============================================================"

# Verify destination filesystem supports symlinks
mkdir -p "$TERMUX_BACKUP_DIR"
TEST_LINK="$TERMUX_BACKUP_DIR/.test_symlink_support"
rm -f "$TEST_LINK"
if ln -s "$TERMUX_BACKUP_DIR" "$TEST_LINK" 2>/dev/null; then
    rm -f "$TEST_LINK"
else
    echo "[-] ERROR: Destination '$TERMUX_BACKUP_DIR' does not support symlinks!"
    echo "    Termux backup must reside on an ext4/btrfs filesystem."
    exit 1
fi

EXCLUDES=(
    "--exclude=.cache/"
    "--exclude=.gradle/caches/"
    "--exclude=.gradle/daemon/"
    "--exclude=.npm/_cacache/"
    "--exclude=node_modules/.cache/"
    "--exclude=.cargo/registry/cache/"
    "--exclude=.thumbnails/"
    "--exclude=*.sock"
)

# Acquire Android kernel wake lock to keep Wi-Fi, USB and CPU active
acquire_wakelock() {
    ssh -p "$PHONE_PORT" -i "$SSH_KEY" "$PHONE_USER@$PHONE_HOST" "su -c 'echo termux_backup > /sys/power/wake_lock 2>/dev/null || true'" >/dev/null 2>&1 || true
}

release_wakelock() {
    ssh -p "$PHONE_PORT" -i "$SSH_KEY" "$PHONE_USER@$PHONE_HOST" "su -c 'echo termux_backup > /sys/power/wake_unlock 2>/dev/null || true'" >/dev/null 2>&1 || true
}

acquire_wakelock
trap release_wakelock EXIT INT TERM

# Retry loop in case connection blips
MAX_RETRIES=5
RETRY_COUNT=0

while [ $RETRY_COUNT -lt $MAX_RETRIES ]; do
    echo "[+] Running Termux rsync (Attempt $((RETRY_COUNT+1))/$MAX_RETRIES)..."
    
    set +e
    rsync $RSYNC_RESUME_FLAGS \
        -e "$RSYNC_SSH" \
        --rsync-path="su -c $REMOTE_RSYNC" \
        "${EXCLUDES[@]}" \
        "$PHONE_USER@$PHONE_HOST:/data/data/com.termux/files/home/" \
        "$TERMUX_BACKUP_DIR/"
    EXIT_CODE=$?
    set -e

    if [ $EXIT_CODE -eq 0 ] || [ $EXIT_CODE -eq 24 ]; then
        echo "[+] Termux backup completed successfully!"
        exit 0
    elif [ $EXIT_CODE -eq 23 ]; then
        echo "[*] Rsync finished with minor non-critical attribute warnings (Exit code 23)."
        echo "[+] Termux backup completed!"
        exit 0
    elif [ $EXIT_CODE -eq 20 ] || [ $EXIT_CODE -eq 12 ] || [ $EXIT_CODE -eq 30 ] || [ $EXIT_CODE -eq 35 ] || [ $EXIT_CODE -eq 255 ]; then
        echo "[!] Connection interrupted or partial transfer (Exit code $EXIT_CODE). Resuming in 5s..."
        acquire_wakelock
        RETRY_COUNT=$((RETRY_COUNT+1))
        sleep 5
    else
        echo "[-] Rsync exited with unhandled error code $EXIT_CODE."
        exit $EXIT_CODE
    fi
done

echo "[-] Max retries reached. Run this script again to resume."
exit 1
