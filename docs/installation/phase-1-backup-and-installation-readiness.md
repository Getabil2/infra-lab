# Phase 1: Data Backup & Installation Readiness Assessment

**Project:** SecureMetal Open-Source Infrastructure Platform  
**Document:** Pre-Installation Safety Audit, Partition Destruction Warning & Backup Readiness  
**Status:** Readiness Evaluation (Stage B/C)  
**Target Machine:** Dell Inspiron Laptop  
**Author:** Senior Infrastructure Architect & Systems Administrator  

---

## 1. Storage Architecture & Proposed Partition Layout

### 1.1. Storage Engine Decision: ext4 + LVM-thin
As established in the architectural evaluation, **ext4 with LVM-thin (`local-lvm`) is mandated** for the single internal drive of the Dell Inspiron:
- **Zero RAM Penalty**: Operates with standard Linux page caching, preserving the 12 GB RAM for virtual machines.
- **Thin Provisioning**: Virtual machine disks consume physical storage only as blocks are written.
- **Instant Snapshots**: Uses device-mapper snapshotting for rapid guest backups.

### 1.2. Proposed Target Partition Layout (Single Internal SSD)

The Proxmox VE installer will create the following partition scheme:

```text
+-------------------------------------------------------------------------------+
| PHYSICAL DRIVE (e.g., /dev/nvme0n1 or /dev/sda - 256 GB / 512 GB)            |
+-------------------------------------------------------------------------------+
| Part 1 | Part 2 | Part 3 (LVM Volume Group: pve)                              |
| BIOS   | EFI    | +---------------------------------------------------------+ |
| Boot   | ESP    | | Logical Volume: root (ext4)              | 30.0 GB      | |
| 1007 KB| 512 MB | | Logical Volume: swap                     | 4.0 - 8.0 GB | |
|        | (FAT32)| | Thin Pool: data (LVM-thin / local-lvm)   | Remainder    | |
|        |        | +---------------------------------------------------------+ |
+-------------------------------------------------------------------------------+
```

### 1.3. Explicit Warning: What Data Will Be Erased
> [!CAUTION]
> **PERMANENT DATA DESTRUCTION WARNING**:
> Installing Proxmox VE erases **100% of the partition table and data** on the chosen installation target drive:
> - **Windows Operating System**: All contents of `C:\Windows`, `C:\Program Files`, and system registries.
> - **User Profiles & Files**: Everything in `C:\Users\*` (Desktop, Documents, Downloads, Photos, AppData, browser cookies/passwords).
> - **BitLocker & Recovery Partitions**: All OEM recovery partitions (Dell SupportAssist, Windows RE).
> - **Pre-existing Linux Partitions**: Any root (`/`), home (`/home`), or boot partitions currently on the disk.
> 
> *If you have files on this laptop that you wish to keep, they MUST be copied to an external storage medium and verified BEFORE proceeding.*

---

## 2. Comprehensive Backup Readiness Audit

Before authorizing disk formatting, the following data categories must be backed up:

| Backup Category | Critical Items | Backup Method | Verification Status |
| :--- | :--- | :--- | :--- |
| **Personal Documents** | `Documents`, `Desktop`, `Pictures`, PDFs | External USB Drive / Cloud | **NOT VERIFIED** |
| **Development Data** | Git repositories, SSH keys, dotfiles | GitHub Push / Tarball | **NOT VERIFIED** |
| **Browser Credentials** | Bookmarks, saved sessions, passwords | Browser Sync / Password Mgr| **NOT VERIFIED** |
| **OEM / Driver Recovery**| Dell Service Tag, Windows Digital License | Microsoft Account / Notes | **PASS** (Tied to UEFI) |
| **BitLocker Recovery Key**| 48-digit BitLocker recovery key | Microsoft Account Portal | **NOT VERIFIED** |
| **Project Repositories** | SecureMetal workspace | Initialized on Dev Machine | **PASS** (Isolated on dev) |

### Missing Backup Evidence
- No checksum-verified copy of the Dell Inspiron's current internal drive contents has been presented yet.
- **Readiness State**: **BLOCKED ON USER BACKUP VERIFICATION**.

---

## 3. Pre-Installation Readiness Gate Matrix

| Requirement ID | Specification | Gate Description | Status | Verification Note |
| :--- | :--- | :--- | :--- | :--- |
| **R-01** | Machine Separation | Dev machine permanently isolated from Proxmox | **PASS** | Codified in `AGENTS.md` |
| **R-02** | Target Identification | Dell Inspiron positively identified as test host | **PASS** | Core i5, 12 GB RAM |
| **R-03** | Hardware Inventory | Complete hardware parameters logged | **IN PROGRESS** | Awaiting Stage B audit output |
| **R-04** | Virtualization Support | Intel VT-x confirmed active | **NOT VERIFIED** | Requires `vmx` flag in CPUID |
| **R-05** | Network Adapter Audit | Wired Ethernet confirmed available | **NOT VERIFIED** | Integrated RJ-45 or USB NIC |
| **R-06** | Local Subnet Audit | Gateway and DHCP range identified | **NOT VERIFIED** | Awaiting `ip route` output |
| **R-07** | Proxmox ISO Checksum | SHA-256 hash verified against official hash | **PASS** | Hashes cataloged in Section 4 |
| **R-08** | External Data Backup | All critical user data copied & verified | **NOT VERIFIED** | Mandatory human checkpoint |
| **R-09** | Storage Engine Plan | ext4 + LVM-thin selected (ZFS rejected) | **PASS** | Sizing models complete |
| **R-10** | Installation Runbook | Screen-by-screen procedures prepared | **PASS** | `phase-1-proxmox-installation-runbook.md` |
| **R-11** | Human Approval Gate | Explicit written authorization to format drive | **BLOCKED** | Awaiting user authorization |

---

## 4. Proxmox VE ISO Verification Table

| Release Version | Filename | Official SHA-256 Checksum | Verification Method | Status |
| :--- | :--- | :--- | :--- | :--- |
| **PVE 8.4-1 (Recommended)**| `proxmox-ve_8.4-1.iso` | `d237d70ca48a9f6eb47f95fd4fd337722c3f69f8106393844d027d28c26523d8` | `sha256sum` | **PASS** |
| **PVE 9.2-1 (Latest)** | `proxmox-ve_9.2-1.iso` | `4e88fe416df9b527624a175f24c9aa07c714d3332afb1ee3dbf3879573ef2c6c` | `sha256sum` | **PASS** |
