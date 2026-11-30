#!/usr/bin/env bash
# ==============================================================================
# Xiaomi Redmi 12C (23028RNCAG / water) Safe Debloat Script
# Run via ADB over Wi-Fi (192.168.0.105:5555)
# All uninstalled packages can be restored via:
#   adb -s 192.168.0.105:5555 shell cmd package install-existing <package>
# ==============================================================================
set -e

DEVICE="${1:-192.168.0.105:5555}"

# Tier 1: Xiaomi / MIUI Ads, Analytics & Telemetry (100% Safe)
TIER1_MIUI_ADS=(
    "com.miui.analytics.go"            # MIUI Analytics & Ad Tracker
    "com.miui.android.fashiongallery"  # Glance / Wallpaper Carousel Lockscreen Ads
    "com.miui.bugreport"               # MIUI Telemetry Bug Report
    "com.xiaomi.discover"              # Discover / System App Updater Ads
    "com.xiaomi.mipicks"               # GetApps / Mi Picks Store
    "com.xiaomi.glgm"                  # Game Center
    "com.miui.cleaner.go"              # Cheetah Mobile-based Cleaner with Ads
    "com.mi.globallayout"              # Global Layout Ad Recommendations
    "com.miui.videoplayer"             # Mi Video (Push Notification Ads)
    "com.miui.player"                  # Mi Music (Ad-Heavy)
    "com.go.browser"                   # Mint / Go Browser
)

# Tier 2: Facebook Telemetry & Background Daemons (100% Safe)
TIER2_FACEBOOK=(
    "com.facebook.appmanager"
    "com.facebook.services"
    "com.facebook.system"
)

# Tier 3: Pre-installed 3rd-Party Bloat (Safe)
TIER3_THIRD_PARTY=(
    "com.zhiliaoapp.musically"         # TikTok Pre-install
    "com.playhd.videoplayer.fastvideo" # Third-party Ad Video Player
    "com.wdstechnology.android.kryten" # Carrier Provisioning Bloat
)

echo "============================================================"
echo " Debloating Xiaomi Redmi 12C ($DEVICE)"
echo "============================================================"

debloat_list() {
    local category="$1"
    shift
    local packages=("$@")
    echo ""
    echo "[*] Processing $category..."
    for pkg in "${packages[@]}"; do
        echo -n "  • $pkg: "
        if adb -s "$DEVICE" shell pm list packages | grep -q "^package:$pkg$"; then
            RES=$(adb -s "$DEVICE" shell pm uninstall -k --user 0 "$pkg" 2>&1 || true)
            echo "$RES"
        else
            echo "Already removed or not present."
        fi
    done
}

debloat_list "Tier 1: MIUI Ads & Telemetry" "${TIER1_MIUI_ADS[@]}"
debloat_list "Tier 2: Facebook Daemons" "${TIER2_FACEBOOK[@]}"
debloat_list "Tier 3: Pre-installed Bloatware" "${TIER3_THIRD_PARTY[@]}"

echo ""
echo "============================================================"
echo " [SUCCESS] Safe debloating complete on $DEVICE!"
echo " Note: To restore any package at any time, run:"
echo " adb -s $DEVICE shell cmd package install-existing <package_name>"
echo "============================================================"
