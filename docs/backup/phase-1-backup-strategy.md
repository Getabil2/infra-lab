# Phase 1: Backup & Disaster Recovery Strategy

**Project:** SecureMetal Open-Source Infrastructure Platform  
**Document:** Backup Topologies, Retention Schedules & Recovery Procedures  
**Status:** Strategy Specification  
**Target:** Dell Inspiron Proxmox Host & Guest VM Data  
**Author:** Senior Infrastructure Architect & Systems Administrator  

---

## 1. Multi-Tier Backup Architecture

A single internal SSD is a single point of failure. The Phase 1 backup architecture distributes backups across two distinct tiers:

```text
+-------------------------------------------------------------+
|               DELL INSPIRON HYPERVISOR                      |
|  - Host Configurations (/etc/pve, /etc/network)             |
|  - Active Virtual Machines (sm-ubuntu-01)                   |
+-------------------------------------------------------------+
                               |
            +------------------+------------------+
            | (Nightly vzdump)                    | (Weekly Restic Encrypted Sync)
            v                                     v
+-----------------------+             +-----------------------+
|  Tier 1: External USB |             |  Tier 2: Offsite /    |
|   Hard Drive Backup   |             |   Secondary Workstation|
|  (Proxmox vzdump file)|             |  (AES-256 Repository) |
+-----------------------+             +-----------------------+
```

---

## 2. Backup Methods Evaluated

| Backup Tool | Storage Target | Encryption | Performance | Phase 1 Role |
| :--- | :--- | :--- | :--- | :--- |
| **Proxmox `vzdump`** | External USB Drive | Optional Zstandard | High (consistent live snapshot via QEMU) | **Primary VM Snapshot Engine** |
| **Restic** | External Drive / Workstation | AES-256 Native | High (variable chunk deduplication) | **File & Configuration Backup** |
| **Proxmox Backup Server (PBS)**| Dedicated Network Host | Full Chunk Deduplication | Maximum | **Deferred to Phase 2/3 (requires 2nd host)** |

---

## 3. Implementation Plan: Proxmox `vzdump` to External Storage

### 1. External Backup Storage Mount
An external USB storage drive (ext4 formatted) is connected to the Dell Inspiron and mounted at `/mnt/usb-backup`.

In Proxmox Web GUI or CLI:
```bash
# TARGET: DELL INSPIRON CONSOLE / SSH
pvesm add dir external-backup --path /mnt/usb-backup --content backup --prune-backups keep-daily=7,keep-weekly=4
```

### 2. Automated Scheduled Backup Job
Scheduled in `/etc/pve/vzdump.cron` to execute nightly at 02:00:
- **Mode**: `snapshot` (live, zero guest downtime).
- **Compression**: `zstd` (high speed, low CPU impact).
- **Retention**: Keep 7 daily snapshots.
```bash
# Manual CLI execution test
vzdump 101 --storage external-backup --mode snapshot --compress zstd
```

---

## 4. Disaster Recovery & Restoration Drill

A backup is unverified until restored. Phase 1 requires an explicit restore drill:
1. Restore the snapshot as a new test VM ID (`qmrestore /mnt/usb-backup/dump/vzdump-qemu-101-*.vma.zst 201`).
2. Boot VM 201 on an isolated virtual bridge.
3. Validate that the filesystem mounts cleanly and data integrity is 100%.
4. Destroy the test VM 201.
