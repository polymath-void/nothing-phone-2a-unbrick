#!/usr/bin/env bash
# ==============================================================================
# Master Backup Runner: Partitions + Termux + Internal Storage
# Orchestrates full auto-resuming USB backup with logging and timing.
# ==============================================================================
set -e
set -o pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/config.sh"

TIMESTAMP=$(date +"%Y%m%d_%H%M%S")
MASTER_LOG="$LOG_DIR/backup_$TIMESTAMP.log"

echo "============================================================"
echo " Starting Master Backup Pipeline (Fastest USB Mode)"
echo " Device Serial: 00050141R004122"
echo " Phone Host:    $PHONE_HOST:$PHONE_PORT"
echo " Log file:      $MASTER_LOG"
echo "============================================================"

# Test connectivity before starting
echo "[*] Testing connection to $PHONE_HOST..."
if ! ssh -p "$PHONE_PORT" -i "$SSH_KEY" -o ConnectTimeout=5 -o BatchMode=yes "$PHONE_USER@$PHONE_HOST" "echo OK" >/dev/null 2>&1; then
    echo "[-] Connection to $PHONE_HOST failed! Retrying after adb forward..."
    adb forward tcp:8022 tcp:8022 >/dev/null 2>&1 || true
    adb shell "su u0_a337 -c '/data/data/com.termux/files/usr/bin/sshd'" >/dev/null 2>&1 || true
    sleep 2
    if ! ssh -p "$PHONE_PORT" -i "$SSH_KEY" -o ConnectTimeout=5 -o BatchMode=yes "$PHONE_USER@$PHONE_HOST" "echo OK" >/dev/null 2>&1; then
        echo "[-] Connection failed! Ensure device is plugged in and authorized."
        exit 1
    fi
fi
echo "[+] Connection verified over high-speed USB bridge."

START_TIME=$(date +%s)

# Execute Partition Backup
echo ""
echo ">>> [STAGE 1/3] Critical Boot & AVB Partitions Backup <<<"
bash "$SCRIPT_DIR/backup-partitions.sh" 2>&1 | tee -a "$MASTER_LOG"

# Execute Termux Backup
echo ""
echo ">>> [STAGE 2/3] Termux Environment Backup <<<"
bash "$SCRIPT_DIR/backup-termux.sh" 2>&1 | tee -a "$MASTER_LOG"

# Execute Storage Backup
echo ""
echo ">>> [STAGE 3/3] Storage (/sdcard) Backup <<<"
bash "$SCRIPT_DIR/backup-storage.sh" 2>&1 | tee -a "$MASTER_LOG"

END_TIME=$(date +%s)
DURATION=$((END_TIME - START_TIME))

echo ""
echo "============================================================"
echo " Full Backup Completed in $((DURATION / 60))m $((DURATION % 60))s!"
echo " Log saved: $MASTER_LOG"
echo "============================================================"

# Run verification audit
bash "$SCRIPT_DIR/verify-backup.sh" 2>&1 | tee -a "$MASTER_LOG"
