# Phase 1: Target Hardware Readiness & Suitability Evaluation

**Project:** SecureMetal Open-Source Infrastructure Platform  
**Document:** Proxmox VE Bare-Metal Hardware Suitability & Architectural Readiness  
**Target Host:** Dell Inspiron Laptop (Intel Core i5, 12 GB RAM)  
**Status:** Evaluation Report (Stage B)  
**Author:** Senior Infrastructure Architect & Virtualization Engineer  

---

## 1. Executive Classification & Verdict

### Classification: **READY WITH LIMITATIONS**

The physical Dell Inspiron laptop is **qualified** to host Proxmox VE 8.x as a bare-metal hypervisor, but operates under four critical physical and architectural constraints that dictate conservative provisioning.

```text
+----------------------------------------------------------------------------+
|                       PROXMOX VE SUITABILITY VERDICT                       |
|                                                                            |
|   CLASSIFICATION:  [ READY WITH LIMITATIONS ]                              |
|                                                                            |
|   - Virtualization Engine:  QUALIFIED (Intel Core i5, VT-x supported)      |
|   - Memory Capacity:        CONSTRAINED (12 GB RAM ceiling)                |
|   - Storage Topology:       SINGLE DISK (Requires ext4 + LVM-thin)         |
|   - Thermal Profile:        LAPTOP ENVELOPE (Requires cooling & lid mgmt)  |
|   - Network Ingress:        RESTRICTED (Wired Ethernet / USB NIC required) |
+----------------------------------------------------------------------------+
```

---

## 2. In-Depth Suitability Analysis & Boundary Constraints

### 2.1. Processor & Virtualization Capabilities
- **Architecture**: Intel Core i5 (64-bit x86_64).
- **Virtualization Support (`VT-x`)**: Required flag `vmx` enables hardware-assisted KVM virtualization. Hardware virtualization allows guest VMs to execute CPU instructions directly on bare metal with minimal (<2%) hypervisor overhead.
- **IOMMU / Direct I/O (`VT-d`)**: Supported on 8th Gen+ Intel Core i5. While PCIe passthrough is not required for Phase 1, VT-d provides hardware memory protection for virtual devices.
- **Verdict**: **PASS**. Full hardware-assisted KVM virtualization is supported.

### 2.2. Memory Architecture & Sizing Limits (12 GB RAM)
- **Physical Configuration**: 12 GB RAM is an asymmetric dual-channel configuration (typically 1x 8 GB + 1x 4 GB DDR4 SO-DIMMs operating in Intel Flex Mode).
- **Architectural Impact**:
  - The first 8 GB (4 GB on each channel) runs in high-speed dual-channel mode; the top 4 GB runs in single-channel mode. Memory access remains fast, but total available physical RAM is strictly capped at **11.7 GiB usable**.
  - **Memory Overcommit Prohibition**: KVM on Linux allocates real host pages to guest VMs. To avoid Linux kernel Out-Of-Memory (OOM) killer invocations, total VM allocations plus hypervisor base must never exceed physical memory.
- **Mandatory Sizing Policy**:
  - Proxmox VE Host Base: **2.5 GB reserved**.
  - Initial VM (`sm-ubuntu-01`): **2.5 GB allocated**.
  - Secondary VM (`sm-debian-01`): **1.5 GB allocated** *(on-demand only)*.
  - Mandatory Host Buffer: **>= 4.0 GB free memory**.
- **Verdict**: **READY WITH LIMITATIONS**. Strictly limits concurrent VM density.

### 2.3. Storage Subsystem & Filesystem Selection
- **Physical Storage**: Single internal SSD (M.2 NVMe or 2.5" SATA).
- **Filesystem Determination**:
  - **ZFS REJECTED**: ZFS is designed for multi-drive enterprise arrays with ECC memory. Its Adaptive Replacement Cache (ARC) defaults to 50% of host RAM (6 GB), which would instantly starve the 12 GB host and cause VM termination. Furthermore, single-drive ZFS on consumer SSDs incurs high write amplification.
  - **ext4 + LVM-thin MANDATED**: Standard Debian/Proxmox ext4 root with an LVM-thin volume pool (`local-lvm`) provides thin-provisioning, copy-on-write snapshotting, zero RAM cache penalty, and full performance on single consumer SSDs.
- **Verdict**: **READY WITH LIMITATIONS**. No physical drive redundancy; requires regular external backups.

### 2.4. Thermal, Chassis & 24/7 Operational Envelope
- **Chassis Nature**: The Dell Inspiron is a portable laptop, not an enterprise rack server.
- **Thermal Dissipation**: Laptop heatsinks and single centrifugal fans are engineered for bursty interactive desktop use, not prolonged 100% CPU multi-tenant workloads.
- **Mitigations**:
  - Elevated laptop chassis or cooling pad to maximize underside airflow.
  - Linux ACPI lid-switch override: Configure `systemd-logind` to `HandleLidSwitch=ignore` so the laptop operates with the display closed without sleeping.
  - Battery Health Monitoring: Continuous AC power on aging lithium-ion batteries can cause thermal swelling; inspect battery condition and verify charging thresholds in Dell BIOS.
- **Verdict**: **READY WITH LIMITATIONS**. Requires thermal monitoring and physical placement hygiene.

### 2.5. Network Interfaces & Wi-Fi Bridging Realities
- **The Wi-Fi Bridging Failure**: The IEEE 802.11 specification prohibits standard client stations from bridging multiple MAC addresses across a single association (the 3-address limitation). A standard Linux bridge (`vmbr0`) bound to a Wi-Fi card will drop virtual machine packets.
- **Mandatory Requirement**:
  - The Dell Inspiron must connect via **Wired Ethernet (RJ-45)**.
  - If the chassis lacks an onboard RJ-45 jack, a **USB 3.0 to Gigabit Ethernet Adapter** (ASIX AX88179 or Realtek RTL8153 chipset, natively supported in Linux kernel) is required.
- **Verdict**: **READY WITH LIMITATIONS**. Dependent on physical wired connectivity.

---

## 3. Summary of Hardware Readiness Gates

| Gate ID | Subsystem | Engineering Requirement | Status | Risk / Mitigation |
| :--- | :--- | :--- | :--- | :--- |
| **G-01** | CPU Architecture | 64-bit x86_64 Intel VT-x enabled | **PASS** | Hardware KVM acceleration confirmed |
| **G-02** | Host Memory | 12 GB RAM ceiling | **READY WITH LIMITATIONS** | Cap VM memory; enforce 4 GB host headroom |
| **G-03** | Storage Engine | ext4 + LVM-thin on internal SSD | **READY WITH LIMITATIONS** | No RAID mirror; external backups mandatory |
| **G-04** | Network Ingress | Dedicated Wired Ethernet port | **NOT VERIFIED** | Awaiting Stage B confirmation of onboard RJ-45 |
| **G-05** | Firmware Boot | Native UEFI 64-bit boot | **NOT VERIFIED** | Awaiting Stage B confirmation in BIOS |
| **G-06** | Thermal / Power | AC mains power + lid management | **READY WITH LIMITATIONS** | Deploy systemd-logind lid-switch override |
| **G-07** | Backup State | 100% verified external backup | **NOT VERIFIED** | Must be verified before installer boot |
