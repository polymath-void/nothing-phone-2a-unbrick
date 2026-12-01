---
name: pacman-unbrick-bootloader
description: Unbrick, restore bootloaders, and flash firmware/custom ROMs on Android MediaTek Dimensity devices, specifically Nothing Phone (2a) (Pacman / A142 / MT6886). Use when flashing Android partitions via fastboot or fastbootd, unlocking or restoring Little Kernel bootloaders, unbricking BROM/Preloader (0e8d:2000/0e8d:0003), or sideloading custom/stock ROMs.
---

# Nothing Phone (2a) Unbrick & Bootloader Restoration Skill

This skill provides the emergency runbook and tooling workflow for restoring hard-bricked, soft-bricked, or bootlooping Nothing Phone (2a) (`Pacman` / model `A142` / `MT6886` Dimensity 7200 Pro) devices from `/media/polymath/workspace/projects/nothing-phone-2a-unbrick`.

## 1. Quick Emergency Unbrick (Preloader / BROM)

When the device has a black screen, bootloops, or connects as MediaTek Preloader (`0e8d:2000`) or BROM (`0e8d:0003`):

1. **Pre-flight driver preparation**:
   ```bash
   ./scripts/unload-drivers.sh
   ```
   *(Unloads `option`, `usb_wwan`, `cdc_acm` to prevent `EBUSY` `-16` during DA handshake.)*
2. **Execute automated unbrick & bootloader restoration**:
   ```bash
   ./scripts/restore-bootloader.sh
   ```
   Synchronizes all 22 Nothing OS 4.1 coprocessor firmware images (`lk`, `tee`, `dpm`, `vcp`, `spmfw`, `mcupm`, `gz`, `md1img`, etc.) and verified boot/AVB partitions to both Slot A and Slot B via `tools/penumbra/bin/antumbra`, injects `bootonce-bootloader` into `misc`, and reboots into **Fastboot Mode**.

## 2. Native Fastboot Custom ROM Flashing (`0e8d:201c`)

> [!IMPORTANT]
> **Always include `--disable-super-optimization`**. Fastboot v37+ hangs on MediaTek Little Kernel without this flag because `fetch:super` is unsupported.

```bash
./scripts/flash-lunaris-fastboot.sh
```

Under the hood:
```bash
FB="fastboot --disable-super-optimization"

for slot in a b; do
  $FB flash "dtbo_${slot}" rom/lunaris_extracted/dtbo.img
  $FB flash "init_boot_${slot}" rom/lunaris_extracted/init_boot.img
  $FB flash "boot_${slot}" rom/lunaris_extracted/boot.img
  $FB flash "vendor_boot_${slot}" rom/lunaris_extracted/vendor_boot.img
  $FB --disable-verity --disable-verification flash "vbmeta_${slot}" rom/lunaris_extracted/vbmeta.img
done

$FB --set-active=a
$FB reboot recovery
```

## 3. Full Stock Nothing OS 5.0 (`fastboot` + `fastbootd`)

```bash
./scripts/flash-nos50-fastboot.sh
```
Flashes core boot/AVB and coprocessors in LK bootloader, transitions via `fastboot reboot fastboot` (`is-userspace: yes`) for logical partitions (`system`, `system_ext`, `product`, `vendor`, `odm`, `*_dlkm`), sets Slot A active, and formats userdata.

## 4. Custom Recovery Sideloading

Once booted into Custom Recovery:
1. On phone: select **Factory Reset / Format Data** -> Confirm.
2. On phone: select **Apply update** -> **Apply from ADB**.
3. On host terminal:
   ```bash
   ./scripts/sideload-rom.sh
   ```
4. Once completed, select **Reboot system now**.

## 5. Troubleshooting

- **Logo flash then instant power-off**: `dpm.img` / `lk.img` mismatch -> flash matched Nothing OS `dpm`, `vcp`, and `lk` across both slots.
- **Fastboot hangs in `D+`**: Missing `--disable-super-optimization`.
- **No power / no USB**: Battery under ~3.3V UVLO -> leave on wall charger for 15–20 minutes uninterrupted.
