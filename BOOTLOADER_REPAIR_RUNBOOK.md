# Nothing Phone (2a) (A142 / Pacman) Bootloader & Firmware Repair Runbook

**Device Specification:**
- **Model**: Nothing Phone (2a) (`Pacman` / `A142` / `23111`)
- **SoC**: MediaTek Dimensity 7200 Pro (`MT6886`)
- **Serial**: `00050141R004122`
- **Native OS Baseline**: Nothing OS 4.1 (`Pacman_B4.1-260928-1157`) (Android 14)
- **Primary Objective**: Low-level disaster recovery, unbrick, and bootloader restoration to Fastboot Mode.
- **Optional Secondary**: Custom ROM / Lunaris AOSP flashing.

---

## 1. Verified Cryptographic Partition Register

All partitions below are verified bit-perfect against the physical UFS storage:

| Partition | Size (Bytes) | SHA-256 Checksum | Repository Path |
| :--- | :--- | :--- | :--- |
| `boot_a` | 67,108,864 | `2d27d75d6b12acea29676d45f59018dd5b59de3503207fbd0d2a92ed1da0810c` | `partitions/boot_a.img` |
| `vendor_boot_a` | 67,108,864 | `6a805bcc5229d46409250351f73a06d0f3c6dccf41a9ed16c6ec733806cbbd77` | `partitions/vendor_boot_a.img` |
| `init_boot` (Stock) | 8,388,608 | `7a49c3ad5ae6c25c920480725d3ef2741da40d3c25f2c10951fb3e986605e028` | `stock_init_boot.img` |
| `vbmeta_a` | 8,388,608 | `5905afa6a0cd9ade9337fce2191355c55defc735c7a8fd10063e1ea3bd179308` | `partitions/vbmeta_a.img` |
| `vbmeta_system_a`| 8,388,608 | `84cd8ec7d5c65f6ca5409440d2a2adc79839d5064c3594efa1b2f38a1b119b53` | `partitions/vbmeta_system_a.img` |
| `vbmeta_vendor_a`| 8,388,608 | `b071e4f8e8a4331fcc1ad1c57ab94a84f95760836c14d3c3444f6d60d909261b` | `partitions/vbmeta_vendor_a.img` |
| `misc` (Fastboot trigger) | 524,288 | N/A | `partitions/misc_dump.bin` |

---

## 2. Self-Contained Low-Level Unbricking Toolchain

All unbricking utilities are committed directly in `tools/penumbra/`:

* **Unbrick Engine (Linux ELF64)**: `tools/penumbra/bin/antumbra`
* **Unbrick Engine (Windows x64)**: `tools/penumbra/bin/antumbra.exe`
* **Download Agent (DA)**: `tools/penumbra/bin/DA_MT6886.bin`
* **DAA Certificate**: `tools/penumbra/bin/auth_sv6.auth`
* **Preloader**: `tools/penumbra/bin/preloader_raw.img`

### Host Pre-Flight Check (Mandatory):
```bash
# 1. Unload interfering USB kernel drivers (or run ./scripts/unload-drivers.sh)
sudo rmmod option usb_wwan cdc_acm 2>/dev/null || true

# 2. USB Topology Requirement:
# Connect the phone through an external USB 2.0 hub (Terminus ID 1a40:0101).
# Direct motherboard Intel Panther Point xHCI ports crash the MediaTek BROM handshake.
```

---

## 3. One-Click Bootloader Restoration (Unbrick Protocol)

To restore a dead or bootlooping device (black screen, bootloop, corrupt LK) back to **Fastboot Mode**:

Run from the repository root:
```bash
./scripts/restore-bootloader.sh
```

### What this script does automatically:
1. Detects MediaTek Preloader mode (`VID 0e8d`).
2. Unlocks hardware bootloader security state (`seccfg unlock`).
3. Flashes all 22 Nothing OS 4.1 coprocessor images (`firmware/nos41/`) to both Slot A and Slot B (`lk`, `tee`, `dpm`, `vcp`, `spmfw`, `mcupm`, `gz`, `md1img`, etc.).
4. Flashes verified kernel, recovery, and AVB partitions (`firmware/nos41/boot/` and `partitions/`).
5. Injects `bootonce-bootloader` into `misc` partition (`partitions/misc_dump.bin`).
6. Reboots the device cleanly directly into the **Fastboot Menu**.

---

## 4. (Optional) Native Fastboot Flashing for Custom ROMs

Once the device is in Fastboot Mode, flash the Lunaris AOSP boot images:

Run from the repository root:
```bash
./scripts/flash-lunaris-fastboot.sh
```

### Critical Fastboot Invariant:
> [!IMPORTANT]
> Always execute fastboot commands with `--disable-super-optimization` on MediaTek Dimensity devices.
> In Google Fastboot v37, omitting this flag invokes `fetch:super`, which Little Kernel rejects with `remote: 'unknown command'`, hanging the fastboot client in uninterruptible sleep (`D+`).

### Under the hood:
```bash
FB="fastboot --disable-super-optimization"

$FB flash dtbo_a rom/lunaris_extracted/dtbo.img
$FB flash dtbo_b rom/lunaris_extracted/dtbo.img
$FB flash init_boot_a rom/lunaris_extracted/init_boot.img
$FB flash init_boot_b rom/lunaris_extracted/init_boot.img
$FB flash boot_a rom/lunaris_extracted/boot.img
$FB flash boot_b rom/lunaris_extracted/boot.img
$FB flash vendor_boot_a rom/lunaris_extracted/vendor_boot.img
$FB flash vendor_boot_b rom/lunaris_extracted/vendor_boot.img
$FB --disable-verity --disable-verification flash vbmeta_a rom/lunaris_extracted/vbmeta.img
$FB --disable-verity --disable-verification flash vbmeta_b rom/lunaris_extracted/vbmeta.img

fastboot --set-active=a
fastboot reboot recovery
```

---

## 5. (Optional) Custom Recovery Sideload Procedure

1. When the phone boots into the **Lunaris Recovery** GUI:
   - Use volume keys to highlight **Factory reset / Format data** -> Confirm.
   - Highlight **Apply update** -> **Apply from ADB**.
2. Run from the repository root:
   ```bash
   ./scripts/sideload-rom.sh
   ```
   Or manually:
   ```bash
   adb sideload rom/Lunaris-AOSP-Pacman-OFFICIAL-3.13-GMS-2026111308.zip
   ```
3. Once sideload completes (reaches `~47%` or Step 2/2):
   - Highlight **Reboot system now** on the phone screen and press Power to boot into Lunaris AOSP!

---

## 6. Offline Reference & Knowledge Base

Additional architectural docs stored in this repository:
- `docs/mediatek_fastboot_flashing.md`: Detailed protocol & invariant analysis of Fastboot v37 on MT6886.
- `docs/PACMAN_UNBRICK_BOOTLOADER_SKILL.md`: Deep SOP for hardware level recovery, BROM state machine, and partition alignment.

---

## 7. Critical Troubleshooting Reference

* **Phone stuck on "Nothing logo then goes off" / display glitch**:
  - *Cause*: `dpm.img` (Display Power Management) version mismatch with `lk.img`.
  - *Fix*: Flash Nothing OS 4.1 `dpm.img` and `vcp.img` to match the running `lk.img`.
* **Fastboot hangs in uninterruptible sleep (`D+`)**:
  - *Cause*: Fastboot v37 querying dynamic partition super layout on MediaTek Little Kernel.
  - *Fix*: Add `--disable-super-optimization`.
* **Phone black screen / no response to power key**:
  - *Cause*: Low battery cutoff (UVLO). Extensive flashing dropped battery below 3.3V.
  - *Fix*: Connect to wall charger for 15-20 minutes uninterrupted before attempting boot.
