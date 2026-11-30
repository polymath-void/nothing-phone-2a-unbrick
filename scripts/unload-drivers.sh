#!/usr/bin/env bash
# ==============================================================================
# Helper: Unload conflicting Linux USB serial modules before MediaTek DA flashing
# ==============================================================================
echo "Unloading option, usb_wwan, cdc_acm kernel modules..."
if [ "$(id -u)" -eq 0 ]; then
    rmmod option usb_wwan cdc_acm 2>/dev/null || true
else
    sudo rmmod option usb_wwan cdc_acm 2>/dev/null || true
fi
echo "Done."
