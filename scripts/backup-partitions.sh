#!/usr/bin/env bash
# ==============================================================================
# Critical Firmware / Kernel Partition Dumper for Nothing Phone (2a) (A142)
# Dumps raw GKI, Ramdisk, Boot, and AVB partitions via ADB.
# ==============================================================================
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PARTITION_DIR="$(dirname "$SCRIPT_DIR")/partitions"
SERIAL="00050141R004122"
mkdir -p "$PARTITION_DIR"

PARTITIONS=(
    "boot_a"
    "boot_b"
    "init_boot_a"
    "init_boot_b"
    "vendor_boot_a"
    "vendor_boot_b"
    "vbmeta_a"
    "vbmeta_b"
    "vbmeta_system_a"
    "vbmeta_system_b"
    "vbmeta_vendor_a"
    "vbmeta_vendor_b"
)

echo "============================================================"
echo " Dumping Critical Boot & AVB Partitions to: $PARTITION_DIR"
echo "============================================================"

for part in "${PARTITIONS[@]}"; do
    echo -n "[*] Dumping $part... "
    adb -s "$SERIAL" exec-out "dd if=/dev/block/by-name/$part 2>/dev/null" > "$PARTITION_DIR/${part}.img"
    SIZE=$(stat -c %s "$PARTITION_DIR/${part}.img" 2>/dev/null || echo 0)
    echo "Done ($((SIZE / 1024 / 1024)) MB)"
done

echo "[+] Partition dump complete!"
