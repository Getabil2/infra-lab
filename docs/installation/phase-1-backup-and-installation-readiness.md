# Phase 1: Data Backup & Installation Readiness Checklist

**Project:** SecureMetal Open-Source Infrastructure Platform  
**Document:** Pre-Installation Safety Audit, Backup Verification & Readiness Gate  
**Status:** Mandatory Approval Checkpoint (Stage C)  
**Target Machine:** Dell Inspiron Laptop  
**Author:** Senior Infrastructure Architect & Systems Administrator  

---

## 1. Safety Mandate & Irreversibility Warning

> [!CAUTION]
> **DESTRUCTIVE DISK RISK**: The Proxmox Virtual Environment installer replaces the entire partition table on the selected installation target disk. Any pre-existing operating systems (Windows, Ubuntu, dual-boot), user directories, photos, documents, and recovery partitions on that drive will be permanently erased.
> 
> **Zero Automatic Installation Rule**:
> - Neither Antigravity nor any automated script will execute disk formatting or drive partitioning commands.
> - The installation must be manually booted from USB and visually confirmed on the Dell Inspiron hardware console by the human operator.
> - Installation must **NOT** proceed until every item on this readiness checklist is verified and signed off.

---

## 2. Pre-Installation Checklist & Verification Gates

| Step | Readiness Task | Verification Method | Status | Owner |
| :--- | :--- | :--- | :--- | :--- |
| **B-01** | Inspect Existing Operating System | Document installed OS (Windows 10/11 or Linux distro) | Pending Stage B Audit | Human Operator |
| **B-02** | Identify Internal Storage Drive | Run `lsblk` / `smartctl` (Target disk model & size) | Pending Stage B Audit | Human Operator |
| **B-03** | Inventory Critical User Data | Check `/home`, `C:\Users`, documents, browser data | Pending User Review | Human Operator |
| **B-04** | Execute Complete External Backup | Copy to external USB drive or cloud backup | Pending Backup | Human Operator |
| **B-05** | Verify Backup Integrity | Mount external backup drive, test open 5 critical files | Pending Verification | Human Operator |
| **B-06** | Verify Proxmox VE ISO Image | Run `sha256sum` matching official Proxmox hash | Verified in Section 4 | Automated / Human |
| **B-07** | Flash Bootable USB Media | Create USB via BalenaEtcher, Rufus, or `dd` | Ready for Flashing | Human Operator |
| **B-08** | Disconnect External Drives | Unplug all secondary USB storage before installer boot | Safety Gate | Human Operator |
| **B-09** | Confirm Power Connection | Dell Inspiron connected to AC mains power (not battery)| Safety Gate | Human Operator |
| **B-10** | Formal Approval Sign-off | Explicit written stakeholder approval to format disk | **AWAITING APPROVAL** | Stakeholder |

---

## 3. Data Backup Execution Protocol

Before booting the Proxmox installer:

### Option A: If Dell Inspiron currently runs Windows
1. Attach an external USB hard drive or flash drive (minimum 64 GB – 256 GB formatted exFAT or NTFS).
2. Copy critical user folders:
   - `C:\Users\<YourUsername>\Desktop`
   - `C:\Users\<YourUsername>\Documents`
   - `C:\Users\<YourUsername>\Downloads`
   - `C:\Users\<YourUsername>\Pictures`
   - Browser bookmarks and password exports.
3. (Optional but recommended): Create a full Windows System Image via **Control Panel -> Backup and Restore (Windows 7) -> Create a system image** onto the external drive.

### Option B: If Dell Inspiron currently runs Linux
Execute a direct rsync backup to an external storage mount:
```bash
# TARGET: DELL INSPIRON CONSOLE (READ-ONLY SOURCE)
# Replace /media/user/BACKUP with your actual external drive mount path
sudo rsync -avhP --exclude={'*.iso','*.qcow2','.cache','node_modules'} \
    /home/ /media/user/BACKUP/dell_inspiron_home_backup_$(date +%F)/
```

### Backup Verification Step
Unmount the backup drive, attach it to your development machine, and verify that test documents and files open cleanly. Never wipe a drive until you have inspected the backup on a second physical computer.

---

## 4. Proxmox VE ISO Download & Cryptographic Verification

Download the official ISO on your development machine or workstation.

- **Official Source**: `https://www.proxmox.com/en/downloads/category/iso-images-pve`
- **Recommended Release**: **Proxmox VE 8.4-1** (Proven, ultra-stable release based on Debian 12 Bookworm, optimal for 12 GB hardware).
  - *Alternative Release: Proxmox VE 9.2-1 (Latest release).*

### Cryptographic Checksums
```text
File:        proxmox-ve_8.4-1.iso
SHA-256:     d237d70ca48a9f6eb47f95fd4fd337722c3f69f8106393844d027d28c26523d8

File:        proxmox-ve_9.2-1.iso
SHA-256:     4e88fe416df9b527624a175f24c9aa07c714d3332afb1ee3dbf3879573ef2c6c
```

### Verification Command (Execute on Workstation)
```bash
# TARGET: DEVELOPMENT MACHINE
sha256sum proxmox-ve_*.iso
```
The resulting hash MUST match the official string above character-for-character. If the hash differs, delete the file and download again.

---

## 5. Bootable USB Creation Guide

Prepare a dedicated USB flash drive (minimum 4 GB, will be erased):

### Recommended Tool: BalenaEtcher (Cross-platform GUI)
1. Download [BalenaEtcher](https://etcher.balena.io/).
2. Select the verified Proxmox ISO file.
3. Select your target USB drive (double check the drive letter!).
4. Click **Flash!** and await verification.

### Alternative Tool: Rufus (Windows)
1. Select target USB drive.
2. Select Proxmox ISO.
3. When prompted, select **DD Image mode** (critical: ISO mode will fail to boot Proxmox).

### Command-Line Method: `dd` (Linux Workstation)
> [!IMPORTANT]
> Double-check the USB device node with `lsblk` before running `dd`. Never target your host OS drive.
```bash
# TARGET: DEVELOPMENT MACHINE (REPLACE /dev/sdX WITH YOUR USB DRIVE)
sudo dd if=proxmox-ve_8.4-1.iso of=/dev/sdX bs=4M status=progress oflag=sync
```
