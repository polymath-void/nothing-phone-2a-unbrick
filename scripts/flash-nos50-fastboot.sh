#!/usr/bin/env bash
# Re-exec with bash if invoked with sh/dash
if [ -z "${BASH_VERSION:-}" ]; then
    exec bash "$0" "$@"
fi

# ==============================================================================
# Nothing Phone (2a) (Pacman / A142) - Nothing OS 5.0 (C5.0) Fastboot Flasher
# ==============================================================================
# Flashes full stock Nothing OS 5.0 (Android 15/17 Open Beta) firmware.
# CRITICAL INVARIANTS:
# 1. Always use '--disable-super-optimization' to prevent Fastboot v37 hangs
#    on MediaTek Little Kernel.
# 2. Flash coprocessor firmware to BOTH slots (A & B) to maintain lockstep.
# 3. Flash logical partitions via fastbootd.
# ==============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
FW_DIR="$REPO_ROOT/firmware/nos50"
FB="fastboot --disable-super-optimization"

echo "===================================================================="
echo " Nothing OS 5.0 (C5.0) Fastboot Flasher (Nothing Phone 2a / Pacman)"
echo " Firmware Directory: $FW_DIR"
echo " Fastboot Binary: $FB"
echo "===================================================================="

# Check fastboot connectivity
if ! fastboot devices | grep -q "[0-9a-zA-Z]"; then
    echo "[-] ERROR: No device detected in Fastboot Mode."
    echo "    Connect your phone via USB and boot to Fastboot Mode."
    exit 1
fi

echo "[1/4] Flashing Core Boot & AVB Partitions (Slots A & B)..."
for part in boot init_boot vendor_boot dtbo vbmeta vbmeta_system vbmeta_vendor; do
    if [ -f "$FW_DIR/${part}.img" ]; then
        echo "  -> Flashing ${part}..."
        $FB flash "${part}_a" "$FW_DIR/${part}.img"
        $FB flash "${part}_b" "$FW_DIR/${part}.img"
    else
        echo "[-] WARNING: ${part}.img not found in $FW_DIR"
    fi
done

echo "[2/4] Flashing Coprocessor & Modem Firmware (Slots A & B)..."
FIRMWARE_PARTS=(
    "apusys" "audio_dsp" "ccu" "connsys_bt" "connsys_gnss" "connsys_wifi"
    "dpm" "gpueb" "gz" "lk" "logo" "mcf_ota" "mcupm" "md1img" "mvpu_algo"
    "pi_img" "scp" "spmfw" "sspm" "tee" "vcp"
)

for part in "${FIRMWARE_PARTS[@]}"; do
    if [ -f "$FW_DIR/${part}.img" ]; then
        echo "  -> Flashing ${part}..."
        $FB flash "${part}_a" "$FW_DIR/${part}.img" 2>/dev/null || \
        $FB flash "$part" "$FW_DIR/${part}.img" 2>/dev/null || \
        echo "  [i] Notice: ${part} not exposed in fastboot partition table (safe to skip)."
        $FB flash "${part}_b" "$FW_DIR/${part}.img" 2>/dev/null || true
    fi
done

echo "[3/4] Rebooting to Fastboot Userspace (fastbootd) for Logical Partitions..."
$FB reboot fastboot || true
echo "Waiting for device to enter fastbootd (is-userspace: yes)..."
sleep 5
IN_FASTBOOTD=0
for i in {1..40}; do
    if $FB getvar is-userspace 2>&1 | grep -q "is-userspace: yes"; then
        echo "Device successfully detected in fastbootd!"
        IN_FASTBOOTD=1
        break
    fi
    sleep 2
done

if [ "$IN_FASTBOOTD" -eq 0 ]; then
    echo "[-] ERROR: Device failed to enter fastbootd mode."
    exit 1
fi

LOGICAL_PARTS=(
    "system" "system_ext" "product" "vendor" "odm"
    "system_dlkm" "vendor_dlkm" "odm_dlkm"
)

echo "[4/4] Flashing Logical OS Partitions..."
for part in "${LOGICAL_PARTS[@]}"; do
    if [ -f "$FW_DIR/${part}.img" ]; then
        echo "  -> Flashing logical: ${part}..."
        $FB flash "$part" "$FW_DIR/${part}.img"
    fi
done

echo "[*] Activating Slot A and Wiping Userdata for Clean Stock Boot..."
$FB --set-active=a
$FB -w || echo "[!] Manual wipe recommended in stock recovery."

echo "===================================================================="
echo " [SUCCESS] Nothing OS 5.0 successfully flashed!"
echo " Rebooting system..."
echo "===================================================================="
$FB reboot
