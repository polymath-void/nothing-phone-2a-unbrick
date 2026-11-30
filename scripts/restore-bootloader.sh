#!/usr/bin/env bash
# Re-exec with bash if invoked with sh/dash
if [ -z "${BASH_VERSION:-}" ]; then
    exec bash "$0" "$@"
fi

# ==============================================================================
# Nothing Phone (2a) (Pacman / A142 / MT6886) - Standalone Bootloader Restore
# ==============================================================================
# Restores stock Nothing OS 4.1 bootloader, coprocessor firmware, AVB signing,
# and Little Kernel via MediaTek Preloader / BROM exploit (penumbra/antumbra).
# Automatically forces boot into Fastboot Mode via misc partition injection.
# ==============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

ANTUMBRA="$REPO_ROOT/tools/penumbra/bin/antumbra"
DA="$REPO_ROOT/tools/penumbra/bin/DA_MT6886.bin"
AUTH="$REPO_ROOT/tools/penumbra/bin/auth_sv6.auth"
PL="$REPO_ROOT/tools/penumbra/bin/preloader_raw.img"

FW_DIR="$REPO_ROOT/firmware/nos41"
BOOT_DIR="$REPO_ROOT/firmware/nos41/boot"
BK_DIR="$REPO_ROOT/partitions"
MISC_FILE="$BK_DIR/misc_dump.bin"

echo "===================================================================="
echo " Nothing Phone (2a) - Standalone Bootloader Restoration Utility"
echo " Target Model: Pacman / A142 (MediaTek Dimensity 7200 Pro MT6886)"
echo " Firmware Base: Nothing OS 4.1 (Pacman_B4.1-260928-1157)"
echo " Repository: $REPO_ROOT"
echo "===================================================================="

# Validate binary tools and files
for f in "$ANTUMBRA" "$DA" "$AUTH" "$PL" "$MISC_FILE"; do
    if [ ! -f "$f" ]; then
        echo "[-] ERROR: Required file missing: $f"
        exit 1
    fi
done
chmod +x "$ANTUMBRA" 2>/dev/null || true

# Step 1: Unload kernel modules that conflict with MediaTek handshake
echo "[1/5] Checking and unloading conflicting USB kernel modules..."
if [ "$(id -u)" -eq 0 ]; then
    rmmod option usb_wwan cdc_acm 2>/dev/null || true
else
    sudo rmmod option usb_wwan cdc_acm 2>/dev/null || true
fi

# Step 2: Clean stale handshake states
rm -f .antumbra_state "$HOME/.antumbra_state" 2>/dev/null || true

flash() {
    local part="$1"
    local file="$2"
    echo ">>> Flashing partition: $part <- $(basename "$file")"
    "$ANTUMBRA" -v --cli download --da "$DA" --auth "$AUTH" --pl "$PL" "$part" "$file"
}

# Step 3: Wait for MediaTek device
echo "[2/5] Waiting for MediaTek USB device (VID: 0e8d)..."
echo "      (If device is powered off, hold Vol+ and Vol- and connect USB cable)"
while true; do
    if grep -qs "0e8d" /sys/bus/usb/devices/*/idVendor 2>/dev/null; then
        echo "[+] MediaTek Device Detected!"
        break
    fi
    sleep 0.2
done

# Step 4: Unlock seccfg
echo "[3/5] Unlocking Hardware Bootloader Security State (seccfg unlock)..."
"$ANTUMBRA" -v --cli seccfg unlock --da "$DA" --auth "$AUTH" --pl "$PL" || true

# Step 5: Flash Coprocessors & Boot Partitions
echo "[4/5] Flashing Verified Nothing OS 4.1 Coprocessor Firmware & LK..."

echo "--- Slot A: Coprocessors ---"
flash "lk_a" "$FW_DIR/lk.img"
flash "tee_a" "$FW_DIR/tee.img"
flash "dpm_a" "$FW_DIR/dpm.img"
flash "vcp_a" "$FW_DIR/vcp.img"
flash "logo_a" "$FW_DIR/logo.img"
flash "spmfw_a" "$FW_DIR/spmfw.img"
flash "mcupm_a" "$FW_DIR/mcupm.img"
flash "scp_a" "$FW_DIR/scp.img"
flash "sspm_a" "$FW_DIR/sspm.img"
flash "gz_a" "$FW_DIR/gz.img"
flash "md1img_a" "$FW_DIR/md1img.img"
flash "mcf_ota_a" "$FW_DIR/mcf_ota.img"
flash "ccu_a" "$FW_DIR/ccu.img"
flash "apusys_a" "$FW_DIR/apusys.img"
flash "audio_dsp_a" "$FW_DIR/audio_dsp.img"
flash "gpueb_a" "$FW_DIR/gpueb.img"
flash "mvpu_algo_a" "$FW_DIR/mvpu_algo.img"
flash "pi_img_a" "$FW_DIR/pi_img.img"
flash "connsys_bt_a" "$FW_DIR/connsys_bt.img"
flash "connsys_wifi_a" "$FW_DIR/connsys_wifi.img"
flash "connsys_gnss_a" "$FW_DIR/connsys_gnss.img"

echo "--- Slot A: Kernel & AVB ---"
flash "boot_a" "$BOOT_DIR/boot.img"
flash "vendor_boot_a" "$BOOT_DIR/vendor_boot.img"
flash "init_boot_a" "$BOOT_DIR/init_boot.img"
flash "dtbo_a" "$BOOT_DIR/dtbo.img"
flash "vbmeta_a" "$BK_DIR/vbmeta_a.img"
flash "vbmeta_system_a" "$BK_DIR/vbmeta_system_a.img"
flash "vbmeta_vendor_a" "$BK_DIR/vbmeta_vendor_a.img"

echo "--- Slot B: Coprocessors ---"
flash "lk_b" "$FW_DIR/lk.img"
flash "tee_b" "$FW_DIR/tee.img"
flash "dpm_b" "$FW_DIR/dpm.img"
flash "vcp_b" "$FW_DIR/vcp.img"
flash "logo_b" "$FW_DIR/logo.img"
flash "spmfw_b" "$FW_DIR/spmfw.img"
flash "mcupm_b" "$FW_DIR/mcupm.img"
flash "scp_b" "$FW_DIR/scp.img"
flash "sspm_b" "$FW_DIR/sspm.img"
flash "gz_b" "$FW_DIR/gz.img"
flash "md1img_b" "$FW_DIR/md1img.img"
flash "mcf_ota_b" "$FW_DIR/mcf_ota.img"
flash "ccu_b" "$FW_DIR/ccu.img"
flash "apusys_b" "$FW_DIR/apusys.img"
flash "audio_dsp_b" "$FW_DIR/audio_dsp.img"
flash "gpueb_b" "$FW_DIR/gpueb.img"
flash "mvpu_algo_b" "$FW_DIR/mvpu_algo.img"
flash "pi_img_b" "$FW_DIR/pi_img.img"
flash "connsys_bt_b" "$FW_DIR/connsys_bt.img"
flash "connsys_wifi_b" "$FW_DIR/connsys_wifi.img"
flash "connsys_gnss_b" "$FW_DIR/connsys_gnss.img"

echo "--- Slot B: Kernel & AVB ---"
flash "boot_b" "$BOOT_DIR/boot.img"
flash "vendor_boot_b" "$BOOT_DIR/vendor_boot.img"
flash "init_boot_b" "$BOOT_DIR/init_boot.img"
flash "dtbo_b" "$BOOT_DIR/dtbo.img"
flash "vbmeta_b" "$BK_DIR/vbmeta_b.img"
flash "vbmeta_system_b" "$BK_DIR/vbmeta_system_b.img"
flash "vbmeta_vendor_b" "$BK_DIR/vbmeta_vendor_b.img"

echo "--- Injecting Fastboot Command into Misc Partition ---"
flash "misc" "$MISC_FILE"

# Step 6: Reboot to normal (which enters Fastboot due to misc trigger)
echo "[5/5] Re-arming and rebooting device into Fastboot Mode..."
"$ANTUMBRA" -v --cli reboot normal --da "$DA" --auth "$AUTH" --pl "$PL" || true

rm -f .antumbra_state "$HOME/.antumbra_state" 2>/dev/null || true
echo "===================================================================="
echo " [SUCCESS] Complete Bootloader and Coprocessor stack restored!"
echo " The device is now booting into Fastboot Mode."
echo " Next step: Run ./scripts/flash-lunaris-fastboot.sh"
echo "===================================================================="
