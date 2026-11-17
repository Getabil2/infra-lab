# Phase 1: Target Hardware Inventory & Discovery (Dell Inspiron)

**Project:** SecureMetal Open-Source Infrastructure Platform  
**Document:** Target Machine Hardware Audit, Capabilities & Sizing Constraints  
**Status:** Discovery Specification & Pending Field Verification  
**Target Machine:** Dell Inspiron Laptop (Target Test Server)  
**Author:** Senior Infrastructure Architect & Virtualization Engineer  

---

## 1. Governance & Boundary Clarification

> [!WARNING]
> **TARGET MACHINE ONLY**: The commands and inventory documented here apply strictly to the physical **Dell Inspiron laptop**. They must **NEVER** be applied to the development workstation running Antigravity.

Because the Dell Inspiron is an independent physical machine that is not currently network-bridged to this workspace, hardware discovery is executed using non-destructive, read-only commands on the Dell Inspiron console.

---

## 2. Target Machine Hardware Baseline (Known Information)

| Subsystem | Known Baseline | Verification Status | Notes |
| :--- | :--- | :--- | :--- |
| **Manufacturer** | Dell Inc. | Confirmed | Inspiron product line |
| **Model Family** | Inspiron | Pending Field Audit | Exact model number (e.g., 3501, 5570, 7506) |
| **Processor Family**| Intel Core i5 | Pending Field Audit | Generation, core/thread count, base/boost clock |
| **Total Physical RAM**| 12 GB (Asymmetric) | Confirmed | Likely 8 GB + 4 GB DDR4 SO-DIMM configuration |
| **Operating System** | Unverified | Pending Field Audit | Current installed OS and partition table |
| **Internal Storage** | Unverified | Pending Field Audit | SATA SSD, NVMe SSD, or HDD; SMART health status |
| **Wired Network** | Unverified | Pending Field Audit | Integrated RJ-45 100/1000 Mbps or USB dongle needed |
| **Wireless Network** | Unverified | Pending Field Audit | Wi-Fi chipset (Intel / Realtek / Qualcomm Atheros) |
| **BIOS / UEFI Mode** | Unverified | Pending Field Audit | UEFI version, Secure Boot state, VT-x / VT-d |

---

## 3. Read-Only Hardware Discovery Protocol (Execute on Dell Inspiron)

To inspect the Dell Inspiron without altering any system state, execute the following read-only commands from a terminal (if currently running Linux) or from a live Linux USB environment (e.g., Ubuntu Live USB):

```bash
# ------------------------------------------------------------------------------
# TARGET: DELL INSPIRON ONLY (READ-ONLY DISCOVERY)
# ------------------------------------------------------------------------------
echo "=== 1. SYSTEM & MOTHERBOARD ==="
sudo dmidecode -s system-product-name
sudo dmidecode -s system-version
sudo dmidecode -s bios-version

echo "=== 2. PROCESSOR & VIRTUALIZATION EXTENSIONS ==="
lscpu | grep -E "Model name|CPU\(s\):|Thread|Core|Socket|Virtualization|Hypervisor"
egrep -c '(vmx|svm)' /proc/cpuinfo
dmesg | grep -i -E "dmar|iommu"

echo "=== 3. MEMORY TOPOLOGY ==="
free -h
sudo dmidecode --type memory | grep -E "Size:|Speed:|Type:|Locator:"

echo "=== 4. STORAGE DRIVES & PARTITIONS ==="
lsblk -o NAME,SIZE,TYPE,FSTYPE,MOUNTPOINT,MODEL,SERIAL
sudo smartctl -H /dev/sda 2>/dev/null || sudo smartctl -H /dev/nvme0n1 2>/dev/null

echo "=== 5. NETWORK CONTROLLERS ==="
lspci -nnk | grep -iA3 -E "net|ethernet|network|wireless"
ip -br link

echo "=== 6. BATTERY & THERMALS ==="
cat /sys/class/power_supply/BAT*/capacity 2>/dev/null || echo "No battery sysfs"
cat /sys/class/power_supply/BAT*/status 2>/dev/null
paste <(cat /sys/class/thermal/thermal_zone*/type) <(cat /sys/class/thermal/thermal_zone*/temp) | awk '{printf "%-25s %.1f°C\n", $1, $2/1000}'
```

*(Note for Windows: If the machine currently boots Windows, run `msinfo32` and `wmic diskdrive get model,size,status` in PowerShell).*

---

## 4. Hardware Inventory Specification Sheet (Audit Template)

Upon completion of the read-only discovery command, the fields below will be updated with actual audited values:

```text
================================================================================
DELL INSPIRON AUDIT RECORD
================================================================================
Date of Audit:             [Pending Field Audit]
Auditor:                   Infrastructure Engineer / Human Operator
Target Machine:            Dell Inspiron Laptop

1. SYSTEM IDENTITY
- Exact Product Model:     [e.g., Dell Inspiron 15 3501]
- Service Tag / Serial:    [Redacted / Private]
- Motherboard Chipset:     [e.g., Intel Tiger Lake PCH]
- BIOS/UEFI Version:       [e.g., 1.14.0]
- Boot Mode:               [UEFI / Legacy]
- Secure Boot State:       [Enabled / Disabled]

2. CPU CAPABILITIES
- Exact CPU Model:         [e.g., Intel Core i5-1135G7 @ 2.40GHz]
- Physical Cores:          [e.g., 4 Cores]
- Logical Threads:         [e.g., 8 Threads]
- Intel VT-x Support:      [Verified: Yes (flag: vmx present)]
- Intel VT-d (IOMMU):      [Verified: Yes / No]
- AES-NI Acceleration:     [Verified: Yes]

3. MEMORY ARCHITECTURE
- Total Usable RAM:        12.0 GB (11.7 GiB reported)
- Slot 1:                  [e.g., 8 GB DDR4 2666 MT/s SO-DIMM]
- Slot 2:                  [e.g., 4 GB DDR4 2666 MT/s SO-DIMM]
- Operating Mode:          Asymmetric Dual-Channel (Flex Mode)

4. STORAGE SUBSYSTEM
- Drive Type / Protocol:   [NVMe M.2 / SATA III 2.5"]
- Model & Capacity:        [e.g., Kioxia KBG40ZNS256G NVMe 256GB]
- Partition Layout:        [e.g., GPT, EFI (512MB), Windows/Data NTFS]
- SMART Health State:      [PASSED - 0 Reallocated Sectors]

5. NETWORK SUBSYSTEM
- Onboard Ethernet (NIC):  [Present: Realtek RTL8111 1GbE / Not Present]
- Wireless NIC (Wi-Fi):    [e.g., Intel Wireless-AC 9462 / Qualcomm QCA9377]
- Dedicated MAC Address:   [Recorded privately]

6. THERMAL, POWER & CHASSIS
- AC Power Adapter:        [e.g., Dell 45W / 65W Barrel Adapter]
- Battery Health State:    [Good / Fair / Swollen (must remove if swollen)]
- Idle CPU Temperature:    [e.g., 38°C - 44°C]
- Available USB Ports:     [e.g., 2x USB 3.2 Gen 1 Type-A, 1x USB 2.0]
================================================================================
```

---

## 5. Conservative Sizing & Capacity Budget (12 GB RAM Constraint)

Given the **12 GB physical memory ceiling**, the system must be partitioned conservatively to prevent Linux kernel OOM (Out-Of-Memory) events.

```mermaid
pie title Dell Inspiron 12 GB RAM Allocation Budget
    "Proxmox Host OS & Core Daemons" : 3.0
    "Ubuntu VM (sm-ubuntu-01)" : 3.0
    "Debian VM (sm-debian-01 - Deferred)" : 2.0
    "Host Safety Headroom & Buffer" : 4.0
```

### 5.1. Allocation Rules
1. **Proxmox VE Hypervisor Reserve (2.5 – 3.0 GB)**:
   - Base Debian 12 OS, `pvedaemon`, `pve-cluster`, `pvestatd`, `corosync`, QEMU process overhead.
2. **Initial Virtual Machine — `sm-ubuntu-01` (2.5 – 3.0 GB)**:
   - The primary test workload node. Allocated 2 vCPUs and 2560–3072 MB RAM.
3. **Second Virtual Machine — `sm-debian-01` (1.5 – 2.0 GB - Deferred)**:
   - Deployed *only* after `sm-ubuntu-01` is validated and host monitoring proves >= 4.5 GB of free, uncommitted memory.
4. **Host Safety Buffer (>= 4.0 GB)**:
   - Critical buffer ensuring memory ballooning, KVM page caches, and kernel network buffers do not exhaust physical RAM.

### 5.2. Storage Architecture Decision: ext4 + LVM-thin
> [!CRITICAL]
> **ZFS is REJECTED for this 12 GB single-disk laptop.**
> - ZFS ARC cache defaults to 50% of host RAM (6 GB), which would severely starve virtual machines.
> - A laptop typically features a single consumer NVMe or SATA drive without ECC RAM, nullifying ZFS multi-disk parity benefits while increasing write amplification.
> **Decision: Deploy standard Debian/Proxmox ext4 with LVM-thin (`local-lvm`).**
> - LVM-thin provides copy-on-write snapshots, instant VM cloning, zero RAM cache penalty, and thin-provisioned disk allocations.
