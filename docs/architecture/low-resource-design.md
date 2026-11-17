# Low-Resource Infrastructure Design

**Project:** SecureMetal Open-Source Infrastructure Platform  
**Document:** Low-Resource Infrastructure Architecture & Tiered Evolution  
**Status:** Architecture Proposal  
**Author:** Senior Linux Infrastructure Architect & Virtualization Engineer  

---

## 1. Design Constraints & Engineering Principles

A primary failure mode of modern infrastructure automation projects is **premature complexity and resource bloat**. Deploying heavy container orchestrators (Kubernetes), enterprise security information platforms (Wazuh / Elasticsearch), and distributed observability stacks (Prometheus + Grafana + Loki) immediately consumes 16 to 32 GB of memory before a single business workload is operational.

To ensure SecureMetal is fully functional on standard developer hardware—such as a 4-core, 16 GB RAM laptop—the architecture is partitioned into three progressive tiers:

- **Tier A (Minimal Laptop Laboratory)**: Zero new hardware required. Runs natively on an existing Linux workstation using KVM/QEMU and local virtualization tools. Strict memory ceiling: **<= 4 GB total RAM allocated to lab workloads**, leaving the host OS fluid and responsive.
- **Tier B (Intermediate Physical Server)**: A single dedicated bare-metal host running Proxmox VE 8.x, enabling hardware-level isolation, ZFS data integrity, private VLANs, and baseline Prometheus/Grafana monitoring.
- **Tier C (Advanced Production-Like Infrastructure)**: Multi-node clustered bare metal with Ceph/replicated ZFS storage, Corosync high availability, enterprise network segmentation, and centralized Wazuh SIEM monitoring.

### Explicitly Excluded from Initial Stages (Tier A & Early Tier B)
- **Kubernetes / K3s**: Unnecessary control plane overhead (2-4 GB RAM) for local VM lifecycle validation.
- **Wazuh Manager / Elasticsearch / Opensearch**: Minimum 4-8 GB RAM footprint for JVM indexing engines.
- **Multi-Service Observability (Loki, Jaeger, OpenTelemetry)**: Defer until dedicated physical capacity is available in Tier B/C.
- **Desktop Graphical Environments in VMs**: All guest virtual machines operate strictly headless (console/SSH).

---

## 2. Configuration A: Minimal Laptop Laboratory

### 2.1. Host Environment Profile
- **Host Operating System**: Ubuntu Desktop / Server 22.04 or 24.04 LTS (Linux 6.8+ kernel).
- **Host CPU**: Minimum 4 cores / 8 threads (e.g., Intel Core i7-8665U or AMD Ryzen 5).
- **Host RAM**: 16 GB total host memory (with ~7 to 8 GB available for non-desktop tasks).
- **Host Storage**: NVMe SSD with >= 30 GB free space.

### 2.2. Virtualization & Provisioning Architecture
- **Hypervisor**: Native Linux KVM (`/dev/kvm`) with hardware acceleration (Intel VT-x / AMD-V).
- **Management Driver**: `libvirt` daemon (`libvirtd`) communicating via `virsh` CLI and OpenTofu `dmacvicar/libvirt` (or direct QEMU scriptable orchestration).
- **Base Images**: Ubuntu 24.04 LTS (`noble-server-cloudimg-amd64.img`) and Debian 12 (`debian-12-generic-amd64.qcow2`).
- **Disk Virtualization**: Copy-on-Write (CoW) thin-provisioned `qcow2` disks. The base image is marked read-only; VMs create 500 MB - 1.5 GB delta disks, saving gigabytes of storage.
- **Virtual Networking**: Default isolated bridge `virbr0` (`192.168.122.0/24`) providing DNS/DHCP via `dnsmasq` and outbound NAT internet access. No physical interfaces are bridged or exposed.

```mermaid
flowchart TD
    subgraph HostSystem["Host Workstation: Ubuntu Linux (16 GB Total RAM)"]
        HostKernel["Linux Kernel 6.8 with KVM Module (/dev/kvm)"]
        LibvirtDaemon["libvirtd (Virtualization Management API)"]
        HostApps["Host Desktop & IDE (~8 GB RAM)"]
        FreeHeadroom["Host RAM Headroom (~5 GB RAM)"]
        
        subgraph LocalLab["SecureMetal Lab Allocation (Max 3 GB RAM)"]
            virbr0["Virtual Bridge: virbr0 (192.168.122.0/24 NAT)"]
            
            subgraph VM1["sec-node-01 (Ubuntu 24.04 Server)"]
                VM1_CPU["2 vCPUs (Shared)"]
                VM1_RAM["2048 MB RAM"]
                VM1_Disk["qcow2 Overlay (2 GB actual / 15 GB virtual)"]
                VM1_Roles["Roles: Ansible Target, CIS Baseline, WireGuard Node"]
            end
            
            subgraph VM2["sec-node-02 (Debian 12 Server - On Demand)"]
                VM2_CPU["1 vCPU (Shared)"]
                VM2_RAM["1024 MB RAM"]
                VM2_Disk["qcow2 Overlay (1 GB actual / 10 GB virtual)"]
                VM2_Roles["Roles: Multi-Node Mesh Test, Restic Verification"]
            end
            
            virbr0 --> VM1
            virbr0 --> VM2
        end
        
        HostKernel --> LibvirtDaemon
        LibvirtDaemon --> LocalLab
    end
```

### 2.3. Resource Consumption Budget (Configuration A)

| Component | Virtual Allocation | Peak Host Memory | Actual Host Disk | CPU Overcommit |
| :--- | :--- | :--- | :--- | :--- |
| **`sec-node-01` (Active)** | 2 vCPUs / 2048 MB RAM | ~2150 MB (with QEMU overhead) | 2.1 GB (qcow2) | 2:8 threads (0.25:1) |
| **`sec-node-02` (On-Demand)**| 1 vCPU / 1024 MB RAM | ~1100 MB | 1.4 GB (qcow2) | 1:8 threads (0.12:1) |
| **Golden Cloud Images** | N/A | 0 MB (Dormant) | 1.2 GB (Immutable base) | N/A |
| **Total Lab Footprint** | **3 vCPUs / 3 GB RAM** | **~3.25 GB RAM** | **~4.7 GB Disk** | **Safe (<50% host free RAM)**|

---

## 3. Configuration B: Intermediate Physical Server

### 3.1. Hardware Profile
- **Physical Chassis**: 1x Refurbished enterprise SFF workstation, 1U rack server, or Mini-PC (e.g., Minisforum / Intel NUC / Dell OptiPlex Micro).
- **Physical CPU**: 6 to 8 physical cores / 12 to 16 threads (e.g., AMD Ryzen 5/7 or Intel Core i5/i7 12th+ Gen).
- **System Memory**: 32 GB to 64 GB DDR4/DDR5 RAM.
- **Storage Subsystem**: 2x 1 TB NVMe SSDs configured in ZFS Mirror (RAID1) for continuous checksumming and snapshotting.
- **Network Interface**: 2x 1GbE or 2.5GbE NICs (one dedicated to management/WireGuard, one for workload traffic).

### 3.2. Architecture & Virtualization Fleet
- **Operating System**: Proxmox Virtual Environment 8.x (installed bare-metal).
- **Storage Optimization**: ZFS ARC max cache explicitly restricted to **6 GB** (`options zfs zfs_arc_max=6442450944` in `/etc/modprobe.d/zfs.conf`) to prevent ZFS from competing with VMs for RAM.
- **Automation Driver**: OpenTofu running provider `bpg/proxmox`.
- **Private Network Topology**: Proxmox Software Defined Networking (SDN) or Linux 802.1q VLAN tagging across private bridge `vmbr0`.

```mermaid
flowchart TD
    subgraph BareMetalHost["Bare-Metal Server: Proxmox VE 8.x (32-64 GB RAM)"]
        PVE_Kernel["Debian 12 Linux 6.8 Kernel (KVM + ZFS Mirror)"]
        ZFS_Pool["ZFS Pool rpool (RAID1 Mirror, ARC Capped at 6 GB)"]
        PVE_Core["Proxmox VE Daemons (pvedaemon, pve-cluster ~1.5 GB RAM)"]
        
        subgraph SDN["Virtual Network Bridge vmbr0 (VLAN Tagged)"]
            VLAN10["VLAN 10: Management (10.10.10.0/24)"]
            VLAN20["VLAN 20: Core Services (10.10.20.0/24)"]
            VLAN30["VLAN 30: Workloads (10.10.30.0/24)"]
        end
        
        subgraph VMFleet["Dedicated Virtual Fleet (Total RAM: 15 GB)"]
            GW["gw-01 (Gateway)\n1 vCPU / 1 GB RAM\nWireGuard + nftables"]
            SVC["svc-01 (Observability)\n2 vCPUs / 4 GB RAM\nPrometheus + Grafana"]
            APP["app-01 (Hardened Workload)\n4 vCPUs / 6 GB RAM\nDocker + AppArmor + auditd"]
            DATA["data-01 (Database/Storage)\n2 vCPUs / 4 GB RAM\nPostgreSQL / Vaultwarden"]
        end
        
        PVE_Kernel --> SDN
        SDN --> VMFleet
    end
```

### 3.3. Resource Consumption Budget (Configuration B)

| Node | OS | vCPU | RAM | Disk | Responsibility |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **PVE Hypervisor Base** | Debian 12 | Host | 1.5 GB | 30 GB (OS) | Hypervisor host OS, API, and KVM kernel |
| **ZFS ARC Cache** | Kernel | Host | 6.0 GB | Shared | Checksummed read cache (capped via modprobe) |
| **`gw-01`** | Debian 12 | 1 | 1.0 GB | 10 GB | Edge WireGuard router, private DNS (Unbound) |
| **`svc-01`** | Ubuntu 24.04 | 2 | 4.0 GB | 40 GB | Prometheus, Node Exporter, Grafana dashboards |
| **`app-01`** | Ubuntu 24.04 | 4 | 6.0 GB | 60 GB | Hardened Docker host, production container workloads |
| **`data-01`** | Debian 12 | 2 | 4.0 GB | 50 GB | Database services, encrypted local backup repository |
| **System Headroom** | Spare | 7+ threads | **9.5 to 41.5 GB** | 700+ GB | Unallocated RAM for bursts and growth |
| **Total Used** | | **9 vCPUs**| **22.5 GB RAM**| **~190 GB** | **Fits comfortably within 32 GB or 64 GB RAM** |

---

## 4. Configuration C: Advanced Production-Like Infrastructure

### 4.1. Hardware & Cluster Topology
- **Nodes**: 3x Identical Physical Server Nodes configured in a Proxmox VE High-Availability Cluster.
- **Clustering**: Corosync 3 over dedicated, low-latency network heartbeat interfaces (<2ms latency).
- **Shared Storage**: Distributed Ceph pool across 3 nodes (NVMe OSDs) or automated ZFS Storage Replication (every 1-5 minutes).
- **Network Fabric**: Dual 10GbE SFP+ DAC bonds with LACP (802.3ad) for storage/replication; dual 1GbE for management.

### 4.2. Advanced Security & Operations
- **SIEM / HIDS**: **Wazuh Manager & Indexer** deployed on a dedicated VM (4 vCPUs, 8 GB RAM, 120 GB NVMe storage).
- **Log Aggregation**: System audit logs (`auditd`), kernel logs (`dmesg`), and AppArmor denial events shipped securely via encrypted Wazuh agent channels.
- **Continuous Compliance**: Automated periodic scans against CIS Benchmarks Level 1 and Level 2 profiles.
- **Disaster Recovery**: Automated nightly VM snapshots synced to a dedicated offsite Proxmox Backup Server (PBS) or Restic S3 bucket with immutable object locks.

---

## 5. Architectural Parity & Seamless Migration Strategy

A critical design requirement is that transitioning from **Configuration A (Laptop)** to **Configuration B (Physical Proxmox)** requires **zero rewrites** of Ansible playbooks, security policies, or cloud-init declarations.

```mermaid
flowchart LR
    subgraph ConfigA["Phase 1: Laptop Lab (KVM/libvirt)"]
        TofuA["OpenTofu (libvirt module)"]
        CI_A["Cloud-init (shared YAML)"]
        AnsibleA["Ansible Hardening Playbooks"]
    end

    subgraph ConfigB["Phase 2: Bare Metal (Proxmox VE)"]
        TofuB["OpenTofu (bpg/proxmox module)"]
        CI_B["Cloud-init (shared YAML)"]
        AnsibleB["Ansible Hardening Playbooks"]
    end

    CI_A -.->|Identical Payload| CI_B
    AnsibleA ===>|Identical Execution| AnsibleB
    TofuA -->|Provider Switch Only| TofuB
```

### Migration Mechanisms
1. **Cloud-init Template Reusability**: The user-data configuration (setting non-root administrative users, authorized SSH keys, packages, and console setup) is identical for both libvirt and Proxmox.
2. **Abstracted Ansible Inventories**: Ansible targets VMs via standard dynamic inventories or static SSH IP addresses. Whether the VM runs on a laptop's `virbr0` or a physical server's `vmbr0`, the playbooks execute identically.
3. **OpenTofu Module Decoupling**: Compute resources are defined in standardized interfaces (`tofu/modules/kvm_vm` vs `tofu/modules/proxmox_vm`), both outputting the VM IP and hostname into Ansible.
