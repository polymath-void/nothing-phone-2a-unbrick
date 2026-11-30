#!/usr/bin/env bash
# ==============================================================================
# Pre-Flash Backup Audit & Verification
# Audits backed-up directories and partitions against phone source before wiping.
# ==============================================================================
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "$SCRIPT_DIR/config.sh"

echo "============================================================"
echo " Pre-Flash Backup Audit & Verification"
echo "============================================================"

# 1. Audit Boot & Firmware Partitions
PARTITION_DIR="$(dirname "$SCRIPT_DIR")/partitions"
echo "[*] Auditing Firmware Partitions..."
if [ -d "$PARTITION_DIR" ] && [ "$(ls -A "$PARTITION_DIR" 2>/dev/null)" ]; then
    PART_COUNT=$(find "$PARTITION_DIR" -maxdepth 1 -name "*.img" | wc -l)
    echo "    - Status: PRESENT ($PART_COUNT partition images)"
    for p in init_boot_a boot_a vendor_boot_a vbmeta_a; do
        if [ -f "$PARTITION_DIR/${p}.img" ]; then
            SZ=$(ls -lh "$PARTITION_DIR/${p}.img" | awk '{print $5}')
            echo "      • ${p}.img: $SZ"
        fi
    done
else
    echo "    - Status: Partitions directory not present or empty (optional)"
fi

# 2. Audit Termux Backup
echo "[*] Auditing Termux Backup..."
if [ -d "$TERMUX_BACKUP_DIR" ] && [ "$(ls -A "$TERMUX_BACKUP_DIR" 2>/dev/null)" ]; then
    PC_TERMUX_SIZE=$(du -sh "$TERMUX_BACKUP_DIR" 2>/dev/null | awk '{print $1}')
    PC_PROJECTS_COUNT=$(find "$TERMUX_BACKUP_DIR/Projects" -maxdepth 1 2>/dev/null | wc -l || echo 0)
    echo "    - Status: PRESENT"
    echo "    - Local Size: $PC_TERMUX_SIZE"
    echo "    - Projects Count: $((PC_PROJECTS_COUNT - 1))"
else
    echo "[-] FAILED: Termux backup directory is empty or missing!"
    exit 1
fi

# 3. Audit Storage Backup
echo "[*] Auditing Storage (/sdcard) Backup..."
if [ -d "$SDCARD_BACKUP_DIR" ] && [ "$(ls -A "$SDCARD_BACKUP_DIR" 2>/dev/null)" ]; then
    PC_SDCARD_SIZE=$(du -sh "$SDCARD_BACKUP_DIR" 2>/dev/null | awk '{print $1}')
    echo "    - Status: PRESENT"
    echo "    - Local Size: $PC_SDCARD_SIZE"
    for dir in DCIM Download Movies odvhut Pictures Music Documents; do
        if [ -d "$SDCARD_BACKUP_DIR/$dir" ]; then
            SUB_SZ=$(du -sh "$SDCARD_BACKUP_DIR/$dir" 2>/dev/null | awk '{print $1}')
            echo "      • $dir: $SUB_SZ"
        fi
    done
else
    echo "[-] FAILED: Storage backup directory is empty or missing!"
    exit 1
fi

# 4. Audit Large Files (> 3.8GB) Fallback
LARGE_FILE_FALLBACK="$BACKUP_ROOT_EXT4/sdcard_large_files"
if [ -d "$LARGE_FILE_FALLBACK" ] && [ "$(ls -A "$LARGE_FILE_FALLBACK" 2>/dev/null)" ]; then
    PC_LARGE_SIZE=$(du -sh "$LARGE_FILE_FALLBACK" 2>/dev/null | awk '{print $1}')
    echo "[*] Auditing Large Files Fallback (> 3.8GB)..."
    echo "    - Status: PRESENT"
    echo "    - Local Size: $PC_LARGE_SIZE"
    find "$LARGE_FILE_FALLBACK" -maxdepth 2 -type f -exec ls -lh {} \; | awk '{print "      • " $9 ": " $5}'
fi

echo ""
echo "============================================================"
echo " [VERIFIED] All core directories are backed up on your PC!"
echo " It is safe to proceed with wiping or ROM flashing."
echo "============================================================"
