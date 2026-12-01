# Nothing Phone (2a) Unbrick Tool & Disaster Recovery Suite
### Hard-Brick Recovery, Bootloader (LK) Repair & Fastboot Restoration for Nothing Phone (2a) (Pacman / A142 / Dimensity 7200 Pro MT6886)

[![Device: Nothing Phone (2a)](https://img.shields.io/badge/Device-Nothing%20Phone%20(2a)%20(Pacman%20%2F%20A142)-000000.svg)](https://nothing.tech)
[![SoC: Dimensity 7200 Pro](https://img.shields.io/badge/SoC-MediaTek%20MT6886%20(Dimensity%207200%20Pro)-orange.svg)](https://mediatek.com)
[![OS: Linux & Windows](https://img.shields.io/badge/Platform-Linux%20%7C%20Windows-blue.svg)](#)
[![Firmware: Bit-Perfect NOS 4.1](https://img.shields.io/badge/Firmware-Nothing%20OS%204.1%20Bit--Perfect-success.svg)](#)
[![Fastboot Fix: Built-in](https://img.shields.io/badge/Fastboot%20v37-Bypassed%20(--disable--super--optimization)-brightgreen.svg)](#)

> **Keywords & GitHub Topics:** `nothing-phone-2a`, `nothing-phone-2a-unbrick`, `nothing-phone-2a-hard-brick`, `nothing-phone-2a-bootloader-repair`, `pacman`, `a142`, `mt6886`, `dimensity-7200-pro`, `hard-brick-recovery`, `bootloader-fix`, `mediatek-brom`, `antumbra`, `penumbra`, `fastboot-hang-fix`, `dm-verity-red-state`, `little-kernel`

A complete, self-contained offline disaster recovery suite and low-level unbrick toolchain for the **Nothing Phone (2a)** (`Pacman` / model `A142` / `23111` / MediaTek Dimensity 7200 Pro `MT6886`).

---

## 🔍 Symptom & Error Resolution Matrix

Search your exact issue or terminal error below to find the guaranteed root cause and fix:

| Symptom / Terminal Error | Root Cause | Solution |
| :--- | :--- | :--- |
| **Black screen, completely dead, no reaction to power button, no fastboot, no recovery** | Hard brick / UFS bootloader corruption. SoC drops to MediaTek BROM / Preloader (`USB VID 0e8d`). | Run [`./scripts/restore-bootloader.sh`](scripts/restore-bootloader.sh) to flash all 22 Nothing OS 4.1 coprocessor images via `antumbra`. |
| **Phone shows "Nothing" boot logo for 1-2 seconds, glitches, and instantly powers off** | Display Power Management (`dpm.img`) & Video Coprocessor (`vcp.img`) version mismatch with Little Kernel (`lk.img`). | Restore stock Nothing OS 4.1 `dpm.img`, `vcp.img`, and `lk.img` synchronously using [`./scripts/restore-bootloader.sh`](scripts/restore-bootloader.sh). |
| **`fastboot flash boot boot.img` hangs indefinitely in uninterruptible sleep (`D+` state)** | Google Fastboot v37 bug: Fastboot queries `fetch:super` which MediaTek LK rejects with `remote: 'unknown command'`, deadlocking the client. | Always pass `--disable-super-optimization` to Fastboot. (e.g. `fastboot --disable-super-optimization flash boot boot.img`). |
| **Bootloader Menu not showing / Volume Down + Power fails to enter Fastboot** | Broken Bootloader Pointer in `misc` partition or corrupted Little Kernel partition. | Flash byte-accurate `misc_dump.bin` (which injects `bootonce-bootloader`) directly into `misc` partition via BROM/DA. |
| **"Red State: Your device has failed verification and may not work properly"** | Cryptographic AVB (Android Verified Boot) signature mismatch on `vbmeta` or kernel partitions. | Unlock security flags (`seccfg unlock`) and flash signed AVB tables or custom `vbmeta` with `--disable-verity --disable-verification`. |
| **`antumbra` BROM handshake timeout or protocol error on Linux** | Linux kernel drivers `option`, `usb_wwan`, or `cdc_acm` hijack the MediaTek serial endpoint (`0e8d:2000`). | Unload conflicting modules using `sudo rmmod option usb_wwan cdc_acm` (handled automatically by [`./scripts/unload-drivers.sh`](scripts/unload-drivers.sh)). |
| **Device connects and disconnects rapidly in BROM / Preloader mode** | Intel Panther Point xHCI USB controller endpoint timing bug. | **Mandatory hardware fix**: Connect phone via an external USB 2.0 hub (e.g. Terminus ID `1a40:0101`). |
| **Phone shows zero power, won't be detected even in BROM** | Battery Under-Voltage Lockout (UVLO): Extended bootlooping dropped battery cell below 3.3V. | Connect phone to a standard 5V wall charger for 20-30 minutes uninterrupted before retrying. |

---

## ⚡ Quick Start: 2-Step 1-Click Unbrick

### Step 1: Pre-Flight Environment Setup
1. **USB Hardware**: Connect the phone to your PC via an **external USB 2.0 hub**.
2. **Driver Check (Linux)**:
   ```bash
   chmod +x scripts/*.sh
   ./scripts/unload-drivers.sh
   ```

### Step 2: One-Click Bootloader Restoration
Restore a dead or bootlooping phone back to a fully working **Fastboot Mode**:
```bash
./scripts/restore-bootloader.sh
```
*When prompted, hold **Volume Up (+)** and **Volume Down (-)** simultaneously while inserting the USB cable.*

The script will automatically:
1. Catch the device in MediaTek Preloader / BROM mode (`0e8d:2000` / `0e8d:0003`).
2. Unlock hardware bootloader security state (`seccfg unlock`).
3. Flash all 22 verified Nothing OS 4.1 coprocessor images (`lk`, `tee`, `dpm`, `vcp`, `spmfw`, `mcupm`, `gz`, `md1img`, etc.) to both Slot A and Slot B.
4. Flash verified stock kernel, recovery, and AVB tables (`boot`, `vendor_boot`, `init_boot`, `dtbo`, `vbmeta`, `vbmeta_system`, `vbmeta_vendor`).
5. Write the `bootonce-bootloader` flag to the `misc` partition.
6. Reboot the phone directly into the visible **Fastboot Menu**!

---

## 📁 Repository Structure

```
nothing-phone-2a-unbrick/
├── BOOTLOADER_REPAIR_RUNBOOK.md   # Comprehensive technical repair runbook
├── README.md                      # Search-optimized master documentation & guide
├── .gitignore                     # Configured for fast git cloning (ROMs excluded)
├── docs/                          # In-depth architectural & recovery specifications
│   ├── mediatek_fastboot_flashing.md      # Protocol analysis of Fastboot v37 on MT6886
│   └── PACMAN_UNBRICK_BOOTLOADER_SKILL.md # SOP for low-level BROM exploitation
├── tools/penumbra/                # Standalone low-level MT6886 unbrick toolchain
│   ├── bin/antumbra               # Linux x86_64 unbrick executable (v1.0.0)
│   ├── bin/antumbra.exe           # Windows x64 executable
│   ├── bin/DA_MT6886.bin          # MediaTek Dimensity 7200 Pro Download Agent
│   ├── bin/auth_sv6.auth          # DAA cryptographic signature payload
│   └── bin/preloader_raw.img      # Raw factory preloader payload
├── firmware/nos41/                # Verified Nothing OS 4.1 Coprocessor Firmware
│   ├── apusys.img, audio_dsp.img, ccu.img, connsys_bt.img, connsys_gnss.img, connsys_wifi.img
│   ├── dpm.img, gpueb.img, gz.img, lk.img, logo.img, mcf_ota.img, mcupm.img, md1img.img
│   ├── mvpu_algo.img, pi_img.img, scp.img, spmfw.img, sspm.img, tee.img, vcp.img
│   └── boot/                      # Verified NOS 4.1 core boot partitions (boot, vendor_boot, dtbo, etc.)
├── partitions/                    # Physical bit-perfect partition dumps & misc triggers
│   ├── boot_a.img, boot_b.img, vendor_boot_a.img, vendor_boot_b.img
│   ├── init_boot_a.img, init_boot_b.img
│   ├── vbmeta_a.img, vbmeta_b.img, vbmeta_system_*, vbmeta_vendor_*
│   └── misc_dump.bin              # Fastboot trigger flag
└── scripts/                       # Automated execution scripts
    ├── restore-bootloader.sh      # 1-click BROM unbrick & LK bootloader recovery
    ├── flash-lunaris-fastboot.sh  # Lunaris AOSP fastboot flasher (--disable-super-optimization)
    ├── flash-nos50-fastboot.sh    # Nothing OS 5.0 fastboot + fastbootd flasher
    ├── sideload-rom.sh            # Recovery ADB sideload helper
    ├── download-nos41.py          # Parallel downloader for Nothing OS 4.1 stock archives
    ├── unload-drivers.sh          # Linux kernel module cleaner
    ├── backup-partitions.sh       # UFS partition backup utility
    └── verify-backup.sh           # SHA-256 partition integrity verifier
```

---

## 🛡️ Verified Cryptographic Checksums (Nothing OS 4.1 Baseline)

| Partition | Size (Bytes) | SHA-256 Checksum |
| :--- | :--- | :--- |
| `boot_a` | 67,108,864 | `2d27d75d6b12acea29676d45f59018dd5b59de3503207fbd0d2a92ed1da0810c` |
| `vendor_boot_a` | 67,108,864 | `6a805bcc5229d46409250351f73a06d0f3c6dccf41a9ed16c6ec733806cbbd77` |
| `init_boot` (Stock) | 8,388,608 | `7a49c3ad5ae6c25c920480725d3ef2741da40d3c25f2c10951fb3e986605e028` |
| `vbmeta_a` | 8,388,608 | `5905afa6a0cd9ade9337fce2191355c55defc735c7a8fd10063e1ea3bd179308` |
| `vbmeta_system_a` | 8,388,608 | `84cd8ec7d5c65f6ca5409440d2a2adc79839d5064c3594efa1b2f38a1b119b53` |
| `vbmeta_vendor_a` | 8,388,608 | `b071e4f8e8a4331fcc1ad1c57ab94a84f95760836c14d3c3444f6d60d909261b` |

---

## 🖲️ Hardware Button Combinations Reference

| Mode | Key Combination | Timing |
| :--- | :--- | :--- |
| **MediaTek BROM / Preloader Mode** | `Volume Up (+)` + `Volume Down (-)` | Hold both keys while inserting USB-C cable from host PC. |
| **Fastboot Mode** | `Volume Down (-)` + `Power` | Hold until Fastboot menu appears on screen. |
| **Recovery Mode** | In Fastboot menu, use Volume buttons to highlight **Recovery Mode** and press **Power**. |
| **Hard Power Off / Force Reboot** | `Volume Up (+)` + `Power` | Hold firmly for 15 seconds until the device completely resets. |

---

## ⚠️ Critical Invariants (Do Not Skip!)

1. **Never omit `--disable-super-optimization` when using Fastboot v37 on MediaTek Dimensity devices.**
   Modern fastboot queries dynamic partition layout from `super`. MediaTek Little Kernel bootloader rejects `fetch:super`, causing fastboot to hang in an uninterruptible `D+` state.
2. **Never mix Android 15 coprocessors (NOS 5.0) with Android 14 Little Kernel (NOS 4.1).**
   Display Power Management (`dpm.img`) will crash during AMOLED initialization, causing display glitches and immediate power off.
3. **Always use an external USB 2.0 Hub on Linux.**
   Direct USB 3.x host ports can crash during high-speed MediaTek DA upload.

---

## 📦 (Optional) Flashing Custom ROMs

If you wish to flash a custom ROM (such as Lunaris AOSP) after restoring Fastboot Mode:
1. Extract the kernel and recovery images from your custom ROM zip.
2. Flash using `--disable-super-optimization` (or run `./scripts/flash-lunaris-fastboot.sh`):
   ```bash
   FB="fastboot --disable-super-optimization"
   $FB flash dtbo_a dtbo.img
   $FB flash dtbo_b dtbo.img
   $FB flash init_boot_a init_boot.img
   $FB flash init_boot_b init_boot.img
   $FB flash boot_a boot.img
   $FB flash boot_b boot.img
   $FB flash vendor_boot_a vendor_boot.img
   $FB flash vendor_boot_b vendor_boot.img
   $FB --disable-verity --disable-verification flash vbmeta_a vbmeta.img
   $FB --disable-verity --disable-verification flash vbmeta_b vbmeta.img
   $FB --set-active=a
   $FB reboot recovery
   ```
3. In Custom Recovery, select **Factory reset / Format data**, then select **Apply update** -> **Apply from ADB**, and run:
   ```bash
   adb sideload your_custom_rom.zip
   ```

---

## 🤝 Credits & Acknowledgements

- **R0rt1z2**: Creator of `pacman-penumbra` and `antumbra`.
- **MediaTek Inc.**: SoC architecture (Dimensity 7200 Pro MT6886).
- **Nothing Technology Ltd.**: Nothing Phone (2a) hardware platform.
- **Polymath Team**: Bootloader restoration protocol, Dimensity Fastboot v37 bug analysis, and repository consolidation.
