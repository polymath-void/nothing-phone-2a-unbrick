#!/usr/bin/env bash
# ==============================================================================
# Phone Backup Suite Configuration
# Nothing Phone (2a) (A142) -> PC Backup Pipeline
# ==============================================================================

SERIAL="00050141R004122"

# Device Connection
# If ADB USB device is connected, automatically set up USB port forwarding and localhost target
if adb devices 2>/dev/null | grep -q "$SERIAL[[:space:]]\+device"; then
    echo "[+] ADB USB connection detected for A142 ($SERIAL)."
    adb -s "$SERIAL" forward tcp:8022 tcp:8022 >/dev/null 2>&1 || true
    # Ensure Termux sshd is running
    if ! adb -s "$SERIAL" shell "ps -A | grep -q '[s]shd'"; then
        echo "[+] Starting Termux SSH daemon via ADB..."
        adb -s "$SERIAL" shell "su u0_a337 -c '/data/data/com.termux/files/usr/bin/sshd'" >/dev/null 2>&1 || true
    fi
    PHONE_HOST="${PHONE_HOST:-127.0.0.1}"
else
    PHONE_HOST="${PHONE_HOST:-192.168.0.101}"
fi

PHONE_PORT="${PHONE_PORT:-8022}"
PHONE_USER="${PHONE_USER:-u0_a337}"
SSH_KEY="${SSH_KEY:-$HOME/.ssh/id_ed25519}"
REMOTE_RSYNC="/data/data/com.termux/files/usr/bin/rsync"

# Local Target Directories
# Termux MUST be on an ext4 filesystem to preserve Unix symlinks and permissions
BACKUP_ROOT_EXT4="${BACKUP_ROOT_EXT4:-$HOME/phone-backups-A142}"
TERMUX_BACKUP_DIR="${TERMUX_BACKUP_DIR:-$BACKUP_ROOT_EXT4/termux}"

# Storage (/sdcard) can use USRDATA (120GB) if mounted, or fallback to ext4
if [ -d "/media/polymath/USRDATA" ] && [ -w "/media/polymath/USRDATA" ]; then
    SDCARD_BACKUP_DIR="${SDCARD_BACKUP_DIR:-/media/polymath/USRDATA/phone-backups-A142/sdcard}"
else
    SDCARD_BACKUP_DIR="${SDCARD_BACKUP_DIR:-$BACKUP_ROOT_EXT4/sdcard}"
fi

# Log Directory
LOG_DIR="${LOG_DIR:-$BACKUP_ROOT_EXT4/logs}"
mkdir -p "$TERMUX_BACKUP_DIR" "$SDCARD_BACKUP_DIR" "$LOG_DIR"

# Rsync connection options - optimized for USB throughput
RSYNC_SSH="ssh -p $PHONE_PORT -i $SSH_KEY -o StrictHostKeyChecking=accept-new -o ConnectTimeout=15 -o ServerAliveInterval=30 -o ServerAliveCountMax=10 -o TCPKeepAlive=yes -o Compression=no -c aes128-gcm@openssh.com"

# Common Rsync Flags for High-Speed Resumable Transfers
RSYNC_RESUME_FLAGS="-aH --partial --inplace --info=progress2"
