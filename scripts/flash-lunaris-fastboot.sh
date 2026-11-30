#!/usr/bin/env bash
# Re-exec with bash if invoked with sh/dash
if [ -z "${BASH_VERSION:-}" ]; then
    exec bash "$0" "$@"
fi

# ==============================================================================
# Nothing Phone (2a) (Pacman / A142) - Lunaris AOSP Fastboot Flasher
# ==============================================================================
# Flashes extracted Lunaris AOSP boot partitions using native fastboot.
# CRITICAL: Always uses '--disable-super-optimization' to bypass the Google
# Fastboot v37 'fetch:super' stall on MediaTek Dimensity Little Kernel.
# ==============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
ROM_DIR="$REPO_ROOT/rom/lunaris_extracted"
FB="fastboot --disable-super-optimization"

echo "===================================================================="
echo " Lunaris AOSP Native Fastboot Flasher (Nothing Phone 2a / Pacman)"
echo " Image Directory: $ROM_DIR"
echo " Fastboot Invocation: $FB"
echo "===================================================================="

# Verify fastboot connectivity
if ! fastboot devices | grep -q "[0-9a-zA-Z]"; then
    echo "[-] ERROR: No device detected in Fastboot Mode."
    echo "    Please verify USB connection and ensure device shows 'Fastboot Mode'."
    exit 1
fi

for f in "$ROM_DIR/dtbo.img" "$ROM_DIR/init_boot.img" "$ROM_DIR/boot.img" "$ROM_DIR/vendor_boot.img" "$ROM_DIR/vbmeta.img"; do
    if [ ! -f "$f" ]; then
        echo "[-] ERROR: Required partition image missing: $f"
        exit 1
    fi
done

echo "[1/6] Flashing dtbo (both slots)..."
$FB flash dtbo_a "$ROM_DIR/dtbo.img"
$FB flash dtbo_b "$ROM_DIR/dtbo.img"

echo "[2/6] Flashing init_boot ramdisk (both slots)..."
$FB flash init_boot_a "$ROM_DIR/init_boot.img"
$FB flash init_boot_b "$ROM_DIR/init_boot.img"

echo "[3/6] Flashing GKI boot kernel (both slots)..."
$FB flash boot_a "$ROM_DIR/boot.img"
$FB flash boot_b "$ROM_DIR/boot.img"

echo "[4/6] Flashing vendor_boot Lunaris Recovery (both slots)..."
$FB flash vendor_boot_a "$ROM_DIR/vendor_boot.img"
$FB flash vendor_boot_b "$ROM_DIR/vendor_boot.img"

echo "[5/6] Flashing vbmeta AVB verification bypass (both slots)..."
$FB --disable-verity --disable-verification flash vbmeta_a "$ROM_DIR/vbmeta.img"
$FB --disable-verity --disable-verification flash vbmeta_b "$ROM_DIR/vbmeta.img"

echo "[6/6] Activating slot A and rebooting to Lunaris Recovery..."
fastboot --set-active=a
fastboot reboot recovery

echo "===================================================================="
echo " [SUCCESS] Lunaris core kernel and recovery successfully flashed!"
echo " Phone is now booting into Lunaris Custom Recovery."
echo " Next step: In recovery, select 'Apply update -> Apply from ADB',"
echo " then run: ./scripts/sideload-rom.sh"
echo "===================================================================="
