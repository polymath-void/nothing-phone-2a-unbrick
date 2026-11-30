---
name: pacman-unbrick-bootloader
description: Standard operating procedure and low-level recovery protocol for unbricking and restoring the Nothing Phone (2a) (Pacman / A142 / MT6886 Dimensity 7200 Pro). Use when encountering black screen brick, DM-verity red state, Little Kernel boot loops, or when flashing custom ROMs.
---

# Nothing Phone (2a) Unbrick & Bootloader Restoration Skill

This skill provides an emergency runbook and tooling workflow for restoring hard-bricked, soft-bricked, or bootlooping Nothing Phone (2a) (`Pacman` / model `A142` / MT6886 Dimensity 7200 Pro) devices.

## 1. Quick Emergency Unbrick

When the device has a completely black screen, won't turn on, or only connects as MediaTek Preloader (`0e8d:2000`) or BROM (`0e8d:0003`):

1. **Pre-flight driver preparation**:
   ```bash
   sudo rmmod option usb_wwan cdc_acm 2>/dev/null || true
   ```
2. **Execute automated unbrick & bootloader restoration**:
   ```bash
   /home/polymath/restore_nos41_bootloader.sh
   ```
   This will synchronize all 22 coprocessor firmware images (`lk`, `tee`, `dpm`, `vcp`, `spmfw`, `mcupm`, `gz`, `md1img`, etc.) and verified Nothing OS 4.1 boot partitions (`boot`, `vendor_boot`, `init_boot`, `dtbo`, `vbmeta`) to both Slot A and Slot B, inject `bootonce-bootloader` into `misc`, and reboot the phone into **Fastboot Mode**.

## 2. Native Fastboot Custom ROM Flashing

When the phone is in Fastboot Mode (`0e8d:201c`):

> [!IMPORTANT]
> **Always include `--disable-super-optimization`**. Fastboot v37+ hangs on MediaTek Little Kernel without this flag because `fetch:super` is unsupported.

```bash
FB="fastboot --disable-super-optimization"

# 1. Flash custom recovery and kernel to both slots
$FB flash dtbo_a /media/polymath/workspace/lunaris_extracted/dtbo.img
$FB flash dtbo_b /media/polymath/workspace/lunaris_extracted/dtbo.img
$FB flash init_boot_a /media/polymath/workspace/lunaris_extracted/init_boot.img
$FB flash init_boot_b /media/polymath/workspace/lunaris_extracted/init_boot.img
$FB flash boot_a /media/polymath/workspace/lunaris_extracted/boot.img
$FB flash boot_b /media/polymath/workspace/lunaris_extracted/boot.img
$FB flash vendor_boot_a /media/polymath/workspace/lunaris_extracted/vendor_boot.img
$FB flash vendor_boot_b /media/polymath/workspace/lunaris_extracted/vendor_boot.img
$FB --disable-verity --disable-verification flash vbmeta_a /media/polymath/workspace/lunaris_extracted/vbmeta.img
$FB --disable-verity --disable-verification flash vbmeta_b /media/polymath/workspace/lunaris_extracted/vbmeta.img

# 2. Activate Slot A and boot into Recovery
fastboot --set-active=a
fastboot reboot recovery
```

## 3. Custom ROM Sideloading

Once the device boots into Custom Recovery:
1. On phone: select **Factory Reset / Format Data** -> Confirm.
2. On phone: select **Apply update** -> **Apply from ADB**.
3. On host terminal:
   ```bash
   adb sideload <ROM_ZIP_PATH>
   ```
4. Once completed, select **Reboot system now**.
