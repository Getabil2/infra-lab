# Hardware & Resource Sizing Requirements

**Project:** SecureMetal Open-Source Infrastructure Platform  
**Document:** Hardware Specifications, CPU/RAM/Storage Calculations & Capacity Models  
**Status:** Architecture Proposal  
**Author:** Senior Linux Infrastructure Architect & Virtualization Engineer  

---

## 1. Overview & Capacity Planning Methodology

Capacity planning for sovereign, bare-metal infrastructure requires strict mathematical accounting of physical CPU cores, memory limits, storage I/O operations, and network bandwidth. Unlike elastic public clouds, physical systems operate within hard physical boundaries. Miscalculating memory or I/O leads to Linux Out-Of-Memory (OOM) killer terminations, severe swap thrashing, or hypervisor instability.

This document details the exact hardware baselines, mathematically grounded sizing models, and allocation budgets for all three SecureMetal configurations.

---

## 2. Configuration Profiles & Hardware Specifications

| Specification | Configuration A (Laptop Lab) | Configuration B (Intermediate Server) | Configuration C (Advanced Cluster) |
| :--- | :--- | :--- | :--- |
| **Target Hardware** | Existing Laptop / Workstation | 1x Dedicated SFF / 1U Server | 3x Clustered 1U/2U Bare-Metal Nodes |
| **Example Models** | Lenovo ThinkPad, Dell Latitude, Framework | Dell OptiPlex 7000 SFF, Minisforum MS-01, Supermicro 1U | Supermicro / Dell PowerEdge R640 / Custom 1U |
| **CPU Architecture** | 64-bit x86_64 with VT-x / AMD-V | 64-bit x86_64 with VT-x / AMD-V | 64-bit x86_64 with VT-x / AMD-V |
| **Physical Cores / Threads** | 4 Cores / 8 Threads | 8 Cores / 16 Threads | 3x (8-16 Cores / 16-32 Threads) = 24-48 Cores |
| **Base CPU Clock** | 1.8 - 2.8 GHz (Boost 4.0+ GHz) | 2.5 - 3.5 GHz (Boost 4.8+ GHz) | 2.2 - 3.0 GHz enterprise server CPU |
| **Host System RAM** | 16 GB DDR4/DDR5 (non-ECC) | 32 GB or 64 GB DDR4/DDR5 (ECC opt.) | 3x 64 GB = 192 GB DDR4 ECC Registered |
| **Primary Storage** | 1x 256 GB+ NVMe SSD | 2x 1 TB NVMe SSD (Enterprise/TLC) | 3x (2x 1 TB NVMe OS/App + 2x 2 TB Ceph NVMe) |
| **Storage Topology** | ext4 / btrfs on LUKS (Single drive) | ZFS Mirror (RAID1) with LZ4 compression | Distributed Ceph Cluster + ZFS boot mirror |
| **Network Interfaces (NIC)** | 1x Integrated 1GbE / Wi-Fi 6 | 2x 2.5GbE RJ-45 (Intel i225/i226) | 2x 1GbE (Mgmt/IPMI) + 2x 10GbE SFP+ (Storage) |
| **Hardware Investment** | **$0 (Repurposed existing hardware)** | **$450 - $750 (Single hardware buy)** | **$2,200 - $3,800 (Multi-node enterprise)** |

---

## 3. Mathematical Resource Sizing Calculations

### 3.1. CPU Core Allocation & Overcommit Ratios

In Linux KVM virtualization, virtual CPUs (vCPUs) are scheduled by the host CFS (Completely Fair Scheduler) as standard Linux thread tasks.

$$\text{CPU Overcommit Ratio} = \frac{\sum \text{Allocated vCPUs}}{\text{Physical Threads on Host}}$$

#### Safe Overcommit Guidelines
1. **Tier A (Laptop Lab)**: Max ratio **1:1** to **1.5:1**. On an 8-thread workstation, allocating 3 vCPUs yields a ratio of $3 / 8 = 0.375:1$, ensuring the host desktop GUI, web browser, and developer IDE experience zero micro-stuttering or latency spikes.
2. **Tier B (Intermediate Server)**: Max ratio **2:1** for mixed homelab and dev workloads; **1:1** for latency-sensitive databases. For 16 threads, allocating up to 24 vCPUs is safe for typical homelab load factors (<20% average CPU utilization).
3. **Tier C (Production Cluster)**: Max ratio **1.5:1** across cluster nodes, designed to tolerate an $N-1$ node failure without exceeding 2:1 on remaining nodes during failover.

---

### 3.2. RAM Allocation & Memory Safety Formulas

#### The Zero-Overcommit Virtualization Rule
> [!CRITICAL]
> Unlike VMware ESXi, which features transparent page sharing (TPS) and memory ballooning, **KVM does not automatically overcommit memory safely without risking the Linux Out-Of-Memory (OOM) killer**. If total memory requested by running VMs and host processes exceeds physical RAM + swap, the Linux kernel terminates the highest `oom_score` process—which is invariably a QEMU VM process.
> **Rule: The sum of all active VM memory allocations + hypervisor reserve + ZFS ARC cache MUST be $\le 90\%$ of total physical RAM.**

$$\text{RAM}_{\text{Available}} = \text{RAM}_{\text{Physical}} - (\text{RAM}_{\text{Host Base}} + \text{RAM}_{\text{ZFS ARC}} + \text{RAM}_{\text{Safety Margin}})$$

#### ZFS ARC Memory Calculation (Tiers B & C)
By default, the OpenZFS Adaptive Replacement Cache (ARC) will consume up to **50% of total host RAM** on Linux. To prevent ZFS from choking guest VMs, ARC memory is explicitly clamped in `/etc/modprobe.d/zfs.conf`:

$$\text{ARC}_{\text{Min}} = 1\text{ GB} = 1073741824 \text{ bytes}$$
$$\text{ARC}_{\text{Max}} = \min(8\text{ GB}, 0.25 \times \text{RAM}_{\text{Physical}})$$

For a **32 GB** Tier B Server:
$$\text{ARC}_{\text{Max}} = \min(8\text{ GB}, 8\text{ GB}) = 8\text{ GB} \implies \text{Set to } 6\text{ GB } (6442450944 \text{ bytes})$$

#### Exact Memory Sizing Breakdown by Tier

```
Configuration A: Laptop (16 GB Host RAM)
├── Host OS Desktop & Background Tools : 7.0 GB
├── Host Working Headroom / IDE / Web  : 5.5 GB
└── SecureMetal Lab Allocation         : 3.5 GB
    ├── sec-node-01 (Ubuntu 24.04)     : 2.0 GB (QEMU footprint ~2.2 GB)
    └── sec-node-02 (Debian 12)        : 1.0 GB (QEMU footprint ~1.1 GB)

Configuration B: Server (32 GB Host RAM)
├── Proxmox VE 8.x Host Daemons        : 2.0 GB
├── ZFS ARC Max Limit                  : 6.0 GB
├── Hypervisor Safety Headroom         : 4.0 GB
└── Provisioned Guest VMs              : 20.0 GB Max (Current Fleet: 15.0 GB)
    ├── gw-01 (WireGuard / Router)     : 1.0 GB
    ├── svc-01 (Prometheus / Grafana)  : 4.0 GB
    ├── app-01 (Hardened Docker)       : 6.0 GB
    └── data-01 (PostgreSQL / Storage) : 4.0 GB

Configuration C: Advanced Node (64 GB Host RAM per Node)
├── Proxmox VE & Corosync Clustered OS : 2.5 GB
├── Ceph OSD Daemons (2 OSDs @ 2GB)    : 4.0 GB
├── ZFS ARC Max Limit                  : 8.0 GB
├── Dynamic Failover Headroom (N-1)    : 16.0 GB
└── Provisioned Guest VMs per Node     : 33.5 GB
    ├── wazuh-manager (SIEM & Indexer) : 8.0 GB (Dedicated to Node 1)
    └── Workload VM Fleet              : 25.5 GB
```

---

## 4. Storage Sizing & Backup Capacity Modeling

### 4.1. Storage Pool Calculation
Storage efficiency relies on thin provisioning, qcow2 Copy-on-Write (CoW), and ZFS LZ4 transparent compression.

| Data Type | Raw Virtual Size | Compression / CoW Ratio | Actual Physical Disk Consumed |
| :--- | :--- | :--- | :--- |
| **Ubuntu 24.04 Base Image** | 2.5 GB | CoW Shared Base | 1.2 GB (stored once) |
| **Debian 12 Base Image** | 2.0 GB | CoW Shared Base | 0.8 GB (stored once) |
| **VM OS Root Disks (Delta)** | 15 GB virtual per VM | Thin-provisioned (CoW) | 1.5 - 2.5 GB actual per VM |
| **Application & Log Volumes** | 20 - 50 GB per VM | ZFS LZ4 (Avg 1.4:1 ratio) | 14 - 35 GB actual per VM |

### 4.2. Restic Encrypted Backup Retention Formula

Restic deduplicates data at the variable-length content chunk level (CDC). Backup retention follows the standard grandfather-father-son compliance model:
- **Keep 7 Daily snapshots**
- **Keep 4 Weekly snapshots**
- **Keep 6 Monthly snapshots**

$$\text{Backup Storage}_{\text{Total}} = \text{Data}_{\text{Initial}} + (\text{Snapshots} \times \Delta_{\text{Daily Change}} \times (1 - \text{Dedup Ratio}))$$

Given:
- Initial base VM image data to backup: $40\text{ GB}$
- Daily delta change rate ($\Delta_{\text{Daily}}$): $2\text{ GB/day}$
- Restic CDC deduplication & LZ4 compression ratio: $60\%$ reduction ($0.40$ written)
- Total retention snapshots: 17 snapshots over 180 days

$$\text{Storage Required} \approx 40\text{ GB} + (180 \text{ days} \times 2\text{ GB/day} \times 0.40) = 40\text{ GB} + 144\text{ GB} = \mathbf{184\text{ GB}}$$

A single 500 GB backup drive or offsite S3 storage bucket provides more than **2.5 years of continuous encrypted historical snapshots**.

---

## 5. Network Hardware & Throughput Requirements

```mermaid
graph TD
    subgraph HostNetworking["Bare-Metal Network Architecture (Tier B / C)"]
        NIC1["Physical NIC 1: 1GbE / 2.5GbE\n(WAN / Ingress / WireGuard)"]
        NIC2["Physical NIC 2: 2.5GbE / 10GbE\n(LAN / Cluster Replication)"]
        
        vmbr0["Proxmox Bridge vmbr0\n(Management & Workloads)"]
        vmbr1["Proxmox Bridge vmbr1 / SDN\n(Storage & Corosync Low Latency)"]
        
        NIC1 --> vmbr0
        NIC2 --> vmbr1
        
        vmbr0 -->|VLAN 10| MgmtTraffic["Management: SSH, API, WireGuard (<5 Mbps)"]
        vmbr0 -->|VLAN 20/30| AppTraffic["App Workloads & Metrics (50-200 Mbps)"]
        vmbr1 -->|Isolated MTU 9000| StorageTraffic["ZFS / Ceph Sync & Backups (1000-9000 Mbps)"]
    end
```

### Network Latency & MTU Constraints
- **Corosync Cluster Heartbeat (Tier C)**: Maximum tolerated Round Trip Time (RTT) is **< 5 ms** (ideal < 1.5 ms). Corosync must never traverse public routers or Wi-Fi links; it requires dedicated physical links or private VLANs.
- **Jumbo Frames (MTU 9000)**: Enabled exclusively on `vmbr1` for ZFS send/receive replication and Ceph storage networks to reduce CPU interrupt overhead.
- **Standard MTU (1500)**: Enforced across management, WireGuard, and standard application traffic. WireGuard tunnel interfaces enforce `MTU 1420` to accommodate the 80-byte IPv4/UDP/WireGuard overhead without fragmentation.
