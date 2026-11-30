# MediaTek Android Flashing & Fastboot Invariants

When flashing, rooting, or unbricking MediaTek Dimensity devices (MT6886 / Dimensity 7200 / Nothing Phone 2a `Pacman` / `A142`):

## 1. Google Fastboot v37+ Workaround
- **Invariant**: Always pass `--disable-super-optimization` to all `fastboot flash` commands:
  ```bash
  fastboot --disable-super-optimization flash <partition> <image>
  ```
- **Rationale**: Platform-tools Fastboot v37+ attempts to probe dynamic logical partitions by sending `fetch:super`. On MediaTek Little Kernel, `fetch:super` is an unrecognized command (`remote: 'unknown command'`), permanently hanging the fastboot client in Linux uninterruptible sleep state (`D+`).

## 2. Host USB Driver Hygiene
- **Invariant**: Before launching low-level BROM / Preloader download agents (`antumbra` / `pacman-penumbra`), ensure the conflicting Linux kernel drivers are unloaded:
  ```bash
  sudo rmmod option usb_wwan cdc_acm 2>/dev/null || true
  ```
- **Rationale**: The Linux kernel automatically binds `option` (GSM modem driver) and `cdc_acm` (USB serial driver) to interface 0/1 of MediaTek Preloader (`0e8d:2000`) and BROM (`0e8d:0003`), spamming AT probes and generating `error -16 (EBUSY)` during XML DA handshakes.
- **Topology**: Always route MediaTek USB connections through an external USB 2.0 hub (e.g. Terminus Technology `1a40:0101`) when operating on Intel 7-Series / Panther Point xHCI host controllers to prevent `error -110` / `error -71` handshake timeouts.

## 3. Firmware Co-processor & Display Power Management Parity
- **Invariant**: Never mix firmware coprocessor microcode across major OS branches (e.g., Android 14 Nothing OS 4.1 vs. Android 15 Nothing OS 5.0).
- The following coprocessors must strictly match:
  - `dpm.img` (Display Power Management)
  - `vcp.img` (Video Co-processor)
  - `lk.img` (Little Kernel / Bootloader)
  - `tee.img` (TrustZone / TEE)
- **Failure Symptom**: Mismatched `dpm` causes Little Kernel's AMOLED panel driver to crash on boot, producing display glitches and immediate power cutoffs.

## 4. AVB 2.0 Cryptographic Chain Coherence
- **Invariant**: Root `vbmeta` must always be flashed with its corresponding chained descriptor partitions:
  - `vbmeta_a` / `vbmeta_b`
  - `vbmeta_system_a` / `vbmeta_system_b`
  - `vbmeta_vendor_a` / `vbmeta_vendor_b`
- If disabling verification on custom ROMs, use `--disable-verity --disable-verification` on all `vbmeta` targets.

## 5. Misc Partition Semantics
- Offset `0x00`: Use `bootonce-bootloader\0` to boot into Little Kernel Fastboot menu.
- Offset `0x00`: Use `boot-recovery\0` to boot into Recovery kernel and ramdisk (`vendor_boot`).
- Offset `0x800`: Preserve MediaTek 4-byte slot indicator (`_a\0\0` or `_b\0\0`) and `BCAB` slot table.
- Offset `0x8000`: Preserve MediaTek persistent NV boot parameters (`roms`).
- **Never** write `boot-fastboot\0` to `misc` when dynamic partitions in `super` are unpopulated or corrupted.
