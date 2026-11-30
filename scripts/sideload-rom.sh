#!/usr/bin/env bash
# ==============================================================================
# Nothing Phone (2a) (Pacman / A142) - Recovery ADB Sideload Utility
# ==============================================================================
# Sideloads Lunaris AOSP ROM package onto the device via ADB Recovery interface.
# ==============================================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

DEFAULT_ROM="$REPO_ROOT/rom/Lunaris-AOSP-Pacman-OFFICIAL-3.13-GMS-2026111308.zip"
ROM_FILE="${1:-$DEFAULT_ROM}"

echo "===================================================================="
echo " Lunaris AOSP Automated Sideload Pipeline"
echo " ROM Package: $ROM_FILE"
echo "===================================================================="

if [ ! -f "$ROM_FILE" ]; then
    echo "[-] ERROR: ROM zip file not found at: $ROM_FILE"
    exit 1
fi

echo "Waiting for device in Recovery or Sideload mode..."
echo "(On phone: Select 'Apply update' -> 'Apply from ADB')"

while true; do
    device_line=$(adb devices 2>/dev/null | grep -E "(recovery|sideload)" | head -n 1 || true)
    if [ -n "$device_line" ]; then
        echo "[+] Target device detected: $device_line"
        break
    fi
    sleep 1
done

echo ">>> Beginning ADB Sideload streaming..."
adb sideload "$ROM_FILE"

echo "===================================================================="
echo " [SUCCESS] ADB Sideload stream completed!"
echo " Note: Virtual A/B device updates may report completion at Step 2/2."
echo " Select 'Reboot system now' on the phone screen to boot Lunaris AOSP."
echo "===================================================================="
