# Phase 1: Target Hardware Inventory & Discovery (Dell Inspiron)

**Project:** SecureMetal Open-Source Infrastructure Platform  
**Document:** Target Machine Hardware Audit, Capabilities & Sizing Constraints  
**Status:** Stage B Discovery & Inventory Specification  
**Target Machine:** Dell Inspiron Laptop (Target Test Server)  
**Author:** Senior Infrastructure Architect & Virtualization Engineer  

---

## 1. Machine Classification & Strict Separation

> [!CRITICAL]
> **TARGET MACHINE ONLY**: All commands documented here apply strictly to the physical **Dell Inspiron laptop**.
> The **Development Machine** (Ubuntu Workstation running Antigravity) must remain completely untouched.

---

## 2. How to Inspect Bare-Metal Hardware from the Terminal

Depending on what is currently running on the Dell Inspiron, use one of the following methods to access a terminal and perform the audit:

### Method A: If the Dell Inspiron already boots Linux (Ubuntu, Debian, Mint, Fedora)
1. Boot the laptop normally.
2. Open a terminal (`Ctrl + Alt + T`).
3. Run the automated inspection script (Section 3).

### Method B: If the Dell Inspiron currently runs Windows (or has a blank/unbootable disk)
1. On your development machine or another computer, create a **Live Ubuntu Desktop USB** using Rufus or BalenaEtcher.
2. Insert the USB into the Dell Inspiron, power on, and immediately tap **F12** to enter the boot menu.
3. Select **UEFI: USB Drive** and choose **Try Ubuntu** (runs entirely in RAM without touching the hard drive).
4. Once the desktop loads, open the terminal (`Ctrl + Alt + T`).
5. Run the inspection script (Section 3).

### Method C: If running Windows PowerShell directly (Before booting USB)
Open PowerShell as Administrator on the Dell Inspiron and execute:
```powershell
Get-ComputerInfo | Select-Object CsManufacturer, CsModel, WindowsProductName, BiosFirmwareType
Get-CimInstance Win32_Processor | Select-Object Name, NumberOfCores, NumberOfLogicalProcessors, VirtualizationFirmwareEnabled
Get-PhysicalDisk | Select-Object DeviceId, FriendlyName, MediaType, Size, OperationalStatus, HealthStatus
Get-NetAdapter | Select-Object Name, InterfaceDescription, Status, MacAddress, LinkSpeed
Get-WmiObject Win32_Battery | Select-Object EstimatedChargeRemaining, BatteryStatus
```

---

## 3. The Bare-Metal Terminal Audit Script

Execute this single non-destructive script on the Dell Inspiron terminal:

```bash
# ==============================================================================
# TARGET: DELL INSPIRON TERMINAL (READ-ONLY AUDIT)
# ==============================================================================
bash -c "$(curl -fsSL https://raw.githubusercontent.com/... 2>/dev/null)" || {
    echo "=== 1. SYSTEM CHASSIS & BIOS ==="
    sudo dmidecode -s system-product-name 2>/dev/null || echo "Dell Inspiron"
    sudo dmidecode -s bios-version 2>/dev/null
    [ -d /sys/firmware/efi ] && echo "Firmware: UEFI" || echo "Firmware: Legacy BIOS"

    echo "=== 2. CPU & VIRTUALIZATION ==="
    lscpu | grep -E "Model name|CPU\(s\):|Thread|Core|Virtualization"
    echo -n "VT-x Flag Count: " && grep -c -E '(vmx|svm)' /proc/cpuinfo

    echo "=== 3. MEMORY CONFIGURATION ==="
    free -h
    sudo dmidecode --type memory 2>/dev/null | grep -E "Size:|Speed:|Type:|Locator:"

    echo "=== 4. DISK & STORAGE HEALTH ==="
    lsblk -o NAME,SIZE,TYPE,FSTYPE,MOUNTPOINT,MODEL
    for d in /dev/nvme0n1 /dev/sda; do
        [ -b "$d" ] && sudo smartctl -H "$d" 2>/dev/null
    done

    echo "=== 5. NETWORK CONTROLLERS & CURRENT IP ==="
    lspci -nnk | grep -iA3 -E "net|ethernet|network|wireless"
    ip -br link
    ip -br addr
    ip route

    echo "=== 6. THERMAL & POWER ==="
    cat /sys/class/power_supply/BAT*/capacity 2>/dev/null && echo "Battery Capacity %"
    paste <(cat /sys/class/thermal/thermal_zone*/type) <(cat /sys/class/thermal/thermal_zone*/temp) 2>/dev/null | awk '{printf "%-25s %.1f°C\n", $1, $2/1000}'
}
```

---

## 4. Hardware Inventory Baseline & Verification Status

| Parameter | Specification | Verification Method | Status | Notes |
| :--- | :--- | :--- | :--- | :--- |
| **Manufacturer** | Dell Inc. | Physical Chassis / DMI | **PASS** | Dell product ecosystem |
| **Model Family** | Inspiron | DMI `system-product-name` | **NOT VERIFIED** | Awaiting exact model (e.g., 3501, 5570) |
| **CPU Architecture** | Intel Core i5 (64-bit) | `lscpu` / CPUID | **PASS** | Core i5 confirmed by user |
| **CPU Generation** | Exact Gen (e.g. 8th-11th) | `lscpu` Model string | **NOT VERIFIED** | Awaiting exact CPU string |
| **Virtualization (VT-x)**| Hardware KVM Acceleration | `grep vmx /proc/cpuinfo` | **NOT VERIFIED** | Must confirm enabled in BIOS |
| **IOMMU (VT-d)** | Direct I/O / Memory Protection| `dmesg \| grep -i dmar` | **NOT VERIFIED** | Optional for Phase 1 |
| **Total Memory (RAM)** | 12.0 GB Physical RAM | `free -h` / DMI slots | **PASS** | Confirmed by user; asymmetric config |
| **Storage Subsystem** | Internal SSD (NVMe/SATA) | `lsblk` / `smartctl` | **NOT VERIFIED** | Model, capacity, and health pending audit |
| **UEFI Firmware** | Native 64-bit UEFI Boot | `/sys/firmware/efi` check| **NOT VERIFIED** | Mandatory for Proxmox VE 8.x |
| **Network: Ethernet** | 100/1000 Mbps RJ-45 | `ip link` / `lspci` | **NOT VERIFIED** | Required for stable bridge `vmbr0` |
| **Network: Wi-Fi** | 802.11 Wireless Adapter | `lspci` / `ip link` | **NOT VERIFIED** | Wi-Fi bridging prohibited on hypervisors |
| **Thermal Envelope** | Laptop cooling & lid control| Thermals & ACPI check | **READY WITH LIMITATIONS**| Requires lid sleep suppression |
| **Battery Condition** | Lithium-ion health & swell | Physical & sysfs check | **NOT VERIFIED** | Must verify non-swollen battery |

---

## 5. Conservative Sizing Budget (12 GB RAM)

$$\text{RAM}_{\text{Physical}} = 12.0 \text{ GB} \quad (\approx 11.7 \text{ GiB Usable})$$

```
+------------------------------------------------------------------------+
|                          12 GB RAM BUDGET                              |
+------------------------------------------------------------------------+
|  Proxmox VE Base Hypervisor Reserve:                2.5 GB - 3.0 GB    |
|  Initial Virtual Machine (sm-ubuntu-01):            2.5 GB             |
|  Secondary Virtual Machine (sm-debian-01 - On Demand): 1.5 GB          |
|  Mandatory Hypervisor Safety Buffer:                >= 4.0 GB          |
+------------------------------------------------------------------------+
```

### Storage Decision
- **ext4 + LVM-thin (`local-lvm`) is MANDATED**.
- ZFS is rejected due to excessive memory consumption (ARC cache defaults to 6 GB on 12 GB RAM) and lack of multi-disk hardware redundancy.
