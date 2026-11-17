# Recommended Technology Stack & Architecture

**Project:** SecureMetal Open-Source Infrastructure Platform  
**Document:** Recommended Technology Stack, Architectural Principles & Diagrams  
**Status:** Architecture Proposal  
**Author:** Senior Linux Infrastructure Architect & DevSecOps Engineer  

---

## 1. Architectural Philosophy & Technology Responsibilities

The SecureMetal architecture is governed by five foundational engineering principles:

1. **Zero Software Licensing Overhead**: Only genuine free and open-source software (FOSS) under permissive or copyleft licenses (MIT, Apache 2.0, MPL 2.0, GNU AGPLv3) is utilized. No commercial licenses, forced subscription tiers, or proprietary lock-ins.
2. **Hardware as Primary Investment**: Capital expenditure is channeled exclusively into physical hardware (memory, compute, storage, power protection). Software provides enterprise-grade capabilities through open standards.
3. **Strict Separation of Concerns**: Each tool in the stack owns a single, unambiguous lifecycle responsibility. Tools performing similar functions are not mixed unless their operational domains (e.g., local workstation vs. bare-metal hypervisor) explicitly dictate distinct mechanisms.
4. **Zero Exposed Management Attack Surface**: No hypervisor dashboards, SSH endpoints, or administrative interfaces may ever be exposed to the public Internet. All administrative traffic is routed over encrypted, point-to-point WireGuard tunnels.
5. **Declarative, Auditable, and Reversible**: Every system state—from hypervisor provisioning to kernel sysctl tuning—is defined in code, validated through automated checks, tracked in Git, and designed with explicit rollback procedures.

---

## 2. Technology Responsibility Mapping

The table below defines the sole responsibility for each selected technology and justifies why alternative or overlapping tools are omitted.

| Technology | Architectural Responsibility | Licensing | Justification & Tool Boundaries |
| :--- | :--- | :--- | :--- |
| **KVM / QEMU** | Local Virtualization Engine | GPLv2 / LGPL | Native Linux kernel hypervisor for the **Laptop Laboratory (Tier A)**. Runs on existing Ubuntu workstation without disk repartitioning or dedicated hardware. |
| **Proxmox VE** | Bare-Metal Virtualization Hypervisor | GNU AGPLv3 | Type-1 bare-metal hypervisor platform for **Physical Server (Tier B & C)**. Manages hardware, storage pools (ZFS), and clustering. Does not conflict with KVM because Proxmox utilizes KVM under the hood. |
| **OpenTofu** | Infrastructure Provisioning (IaC) | MPL-2.0 | Provisions virtual hardware: creates VMs, configures vCPUs/RAM/disks, attaches NICs, and binds Cloud-init metadata. Fork of Terraform free from BSL licensing restrictions. |
| **Cloud-init** | Guest OS Initialization | GPLv3 / Apache | Injected by OpenTofu at VM first boot. Sets hostname, creates non-root administrative users, installs authorized SSH keys, and configures static IP networking before Ansible runs. |
| **Ansible** | OS Configuration & Hardening | GPLv3 | Configures the operating system after Cloud-init boots: applies CIS Level 1 hardening, manages packages, configures AppArmor/auditd, deploys Docker services, and enforces drift prevention. |
| **Docker** | Application Process Isolation | Apache 2.0 | Runs internal platform services (Prometheus, Grafana, Restic helpers) as lightweight containers inside provisioned Linux VMs. Avoids VM sprawl for minor utility services. |
| **WireGuard** | Private Administration & Overlay VPN | GPLv2 | High-performance, in-kernel L3 encrypted tunnel. Grants secure administrator access to internal subnets. Eliminates public IP exposure for SSH and hypervisor web GUIs. |
| **AppArmor** | Mandatory Access Control (MAC) | GPLv2 | Restricts capabilities of system daemons and containers at the kernel level. Native to Ubuntu and Debian; chosen over SELinux due to seamless out-of-the-box integration. |
| **auditd** | Linux Security Auditing Subsystem | GPLv2 | Provides tamper-evident logging of security-critical kernel events (privilege escalation, file modifications to `/etc`, user logins, syscall executions). |
| **Restic** | Deduplicated Encrypted Backups | BSD 2-Clause | Cryptographically secure, client-side encrypted, content-addressable backup engine. Backs up host configurations and VM data to local disks and offsite S3 targets with zero server software required. |
| **Prometheus & Grafana** | Observability & Metrics Telemetry | Apache 2.0 / AGPLv3 | Time-series metrics collection (`node_exporter`) and visualization. Phase-delayed: only deployed in Tiers B & C to avoid consuming memory on the Tier A laptop laboratory. |
| **Wazuh** | SIEM & Host Intrusion Detection | Apache 2.0 / GPL | Advanced security monitoring, log analysis, vulnerability detection, and regulatory compliance. Phase-delayed: reserved exclusively for Tier C advanced infrastructure due to resource footprint. |

### Justification for Differentiated Tools
- **Why OpenTofu AND Ansible?** OpenTofu is lifecycle-declarative for cloud/hypervisor *resources* (disks, VMs, NICs) but is poorly suited for mutating OS state. Ansible is state-declarative for *operating systems* (files, packages, services, kernel tunables) but lacks robust hypervisor state reconciliation. Used together, OpenTofu hands off the IP address of newly provisioned VMs to Ansible via an automated dynamic inventory.
- **Why KVM/QEMU AND Proxmox VE?** Proxmox VE requires complete control over the bare-metal host disk and runs its own Debian-derived OS, making it unsuitable for a dual-use developer laptop. KVM/libvirt runs natively inside an existing Ubuntu desktop environment. Because Proxmox also uses KVM/QEMU, cloud images and configurations remain 100% architecturally compatible across tiers.
- **Why Docker AND Virtual Machines?** Virtual machines provide strong hardware-assisted virtualization and kernel isolation, making them mandatory for multi-tenant isolation, hypervisor testing, and OS-level experiments. Docker provides lightweight process isolation with zero virtualization penalty, ideal for running auxiliary microservices (Grafana, exporters) on a single VM.

---

## 3. High-Level System Architecture Diagram

```mermaid
flowchart TD
    subgraph ManagementPlane["Management & Administration (Encrypted Overlay)"]
        AdminStation["Administrator Workstation"]
        WGClient["WireGuard Tunnel (ChaCha20-Poly1305)"]
        GitRepo["Git Repository (OpenTofu / Ansible / Docs)"]
        AdminStation -->|Push / Pull| GitRepo
        AdminStation -->|Encrypted VPN Traffic| WGClient
    end

    subgraph CI_Validation["Continuous Integration & Quality Gates"]
        GHA["GitHub Actions / Local Pre-Commit Runner"]
        Linter["Linters (tofu fmt, yamllint, ansible-lint)"]
        SecScan["Security Scanners (gitleaks, trivy)"]
        DryRun["Dry-Run Validator (tofu plan)"]
        GitRepo --> GHA
        GHA --> Linter
        GHA --> SecScan
        GHA --> DryRun
    end

    subgraph HypervisorLayer["Virtualization & Compute Tier"]
        direction TB
        subgraph TierA["Tier A: Local Laptop Lab"]
            HostKVM["Ubuntu Workstation (Linux 6.8 KVM)"]
            LibvirtBridge["virbr0 (192.168.122.0/24)"]
            VM_Lab1["Lab VM 1 (Ubuntu 24.04 LTS)"]
            VM_Lab2["Lab VM 2 (Debian 12)"]
            HostKVM --> LibvirtBridge
            LibvirtBridge --> VM_Lab1
            LibvirtBridge --> VM_Lab2
        end

        subgraph TierBC["Tier B & C: Bare-Metal Server (Proxmox VE 8.x)"]
            PVEHost["Proxmox VE Hypervisor Host"]
            vmbr0["Internal Bridge (vmbr0 / SDN Private VLANs)"]
            VM_Gateway["Edge Gateway VM (WireGuard + Firewall)"]
            VM_Services["Core Services VM (Docker: Prom/Grafana)"]
            VM_Hardened["Hardened Workload VM (AppArmor + auditd)"]
            PVEHost --> vmbr0
            vmbr0 --> VM_Gateway
            vmbr0 --> VM_Services
            vmbr0 --> VM_Hardened
        end
    end

    subgraph StorageBackup["Data Protection & Disaster Recovery"]
        ResticClient["Restic Backup Engine (AES-256)"]
        LocalNAS["Local ZFS / External Backup Pool"]
        RemoteS3["Offsite Encrypted S3 Repository"]
        ResticClient -->|Snapshots| LocalNAS
        ResticClient -->|Encrypted Remote Sync| RemoteS3
    end

    WGClient -.->|Secure Private Admin| HostKVM
    WGClient ==>|Secure In-Kernel Tunnel| VM_Gateway
    VM_Gateway -->|Routed Private Management| vmbr0
    VM_Hardened --> ResticClient
```

---

## 4. Network Topology & Zero-Trust Access Model

### 4.1. Network Segmentation Zones

The platform segments all network traffic into distinct security zones:

```mermaid
graph LR
    subgraph External["Untrusted / Public Network"]
        Internet(("Internet"))
    end

    subgraph Perimeter["Perimeter Security Gateway"]
        FW["Edge Firewall / NAT"]
        WG_Port["WireGuard Ingress (UDP 51820 Only)"]
    end

    subgraph PrivateSubnets["Encrypted Internal Subnets"]
        VLAN10["VLAN 10: Management (10.10.10.0/24)\nHypervisor API, SSH, Console"]
        VLAN20["VLAN 20: Core Services (10.10.20.0/24)\nPrometheus, Metrics, Internal DNS"]
        VLAN30["VLAN 30: Workloads & Apps (10.10.30.0/24)\nDocker Engines, User Services"]
        VLAN40["VLAN 40: Storage & Backups (10.10.40.0/24)\nRestic Repositories, ZFS Replication"]
    end

    Internet -->|Strict Drop All Default| FW
    Internet -->|Encrypted Handshake| WG_Port
    WG_Port -->|Authenticated In-Kernel Route| VLAN10
    VLAN10 -->|Restricted Management| VLAN20
    VLAN10 -->|Restricted Management| VLAN30
    VLAN30 -->|Backup Ingress Only| VLAN40
```

### 4.2. Ingress & Egress Rules
- **Public Ingress**: Strict `DROP` on all interfaces. The only exposed external port is the single UDP port dedicated to WireGuard (default `51820`).
- **Management Access**: SSH (port 22) and Proxmox Web GUI (port 8006) are exclusively bound to private interface addresses (`10.10.10.0/24`) reachable only through an active WireGuard tunnel.
- **Egress**: Workload subnets allow outbound TCP ports 80/443 for package updates and NTP (port 123). Direct inter-VLAN routing is blocked by default and requires explicit netfilter rules.

---

## 5. Security Architecture (Defense-in-Depth)

The security model implements five overlapping layers of defense:

```mermaid
flowchart TD
    L1["Layer 1: Network Boundary\nWireGuard in-kernel crypto, zero public listening ports, strict UFW/nftables"]
    L2["Layer 2: Hypervisor & Virtualization Boundary\nHardware-enforced VT-x/AMD-V isolation, restricted VM capabilities, QEMU sandboxing"]
    L3["Layer 3: Host OS Kernel Hardening\nSysctl parameters (SYN cookies, ASLR, disable IP forward/source routing), secure mount options (/tmp noexec)"]
    L4["Layer 4: Access Control & Containment\nAppArmor mandatory access profiles, SSH key-only ED25519 authentication, non-root systemd units"]
    L5["Layer 5: Detection, Audit & Recovery\nauditd tamper-evident system logs, immutable Restic encrypted backups, SHA-256 config verification"]

    L1 --> L2 --> L3 --> L4 --> L5
```

### 5.1. Kernel-Level Hardening Specifications
All hosts and guest VMs enforce kernel security via `/etc/sysctl.d/99-securemetal.conf`:
- **Network Stack**:
  - `net.ipv4.ip_forward = 0` (Disabled on all nodes except dedicated router/WireGuard gateway).
  - `net.ipv4.conf.all.accept_source_route = 0` (Prevent source routing attacks).
  - `net.ipv4.conf.all.accept_redirects = 0` (Mitigate ICMP redirect poisoning).
  - `net.ipv4.tcp_syncookies = 1` (SYN flood protection).
  - `net.ipv4.tcp_rfc1337 = 1` (TIME-WAIT assassination protection).
- **Memory & System Protection**:
  - `kernel.randomize_va_space = 2` (Full Address Space Layout Randomization).
  - `fs.protected_hardlinks = 1` & `fs.protected_symlinks = 1` (Prevent symlink exploitation in shared directories).
  - `kernel.kptr_restrict = 2` & `kernel.dmesg_restrict = 1` (Hide kernel memory addresses and ring buffer from non-root).

### 5.2. Mandatory Access Control (AppArmor)
- AppArmor is maintained in `enforce` mode across all Debian and Ubuntu nodes.
- High-risk network daemons (SSH, BIND/Unbound, Docker containers, QEMU guests) run with confined profiles.
- Unconfined processes are flagged during verification scans.

### 5.3. Audit Trail (`auditd`)
- `auditd` is configured with deterministic immutable rules (`-e 2`).
- Critical monitored paths:
  - User privilege escalation: `/etc/sudoers`, `/etc/sudoers.d/`, `/var/log/sudo.log`.
  - Identity & authentication: `/etc/passwd`, `/etc/shadow`, `/etc/pam.d/`.
  - Network configuration: `/etc/network/`, `/etc/netplan/`, `/etc/wireguard/`.
  - Kernel module loading: Monitoring `init_module`, `finit_module`, and `delete_module` system calls.

---

## 6. Repository Structure Design

To maintain strict version control and automated validation, the Git repository is structured as follows:

```
infra_lab/
├── .github/
│   └── workflows/
│       ├── lint-and-validate.yml     # Automated CI syntax, linting, and security scan
│       └── tofu-dryrun.yml            # Automated OpenTofu plan generation
├── .pre-commit-config.yaml           # Pre-commit hooks for developers (gitleaks, linters)
├── docs/                             # Engineering documentation and architectural guides
│   ├── architecture/
│   ├── hardware/
│   ├── cost-analysis/
│   ├── implementation/
│   └── verification/
├── tofu/                             # OpenTofu Infrastructure as Code
│   ├── modules/
│   │   ├── kvm_vm/                   # Local libvirt/KVM VM provisioning module
│   │   ├── proxmox_vm/               # Proxmox bpg/proxmox VM provisioning module
│   │   └── cloud_init/               # Dynamic cloud-init user/network data generator
│   └── environments/
│       ├── laptop/                   # Tier A: Local laptop laboratory configuration
│       │   ├── main.tf
│       │   ├── variables.tf
│       │   └── outputs.tf
│       ├── server/                   # Tier B: Intermediate single bare-metal server
│       │   ├── main.tf
│       │   └── variables.tf
│       └── cluster/                  # Tier C: Advanced multi-node cluster
│           ├── main.tf
│           └── variables.tf
├── ansible/                          # Configuration Management & Hardening
│   ├── ansible.cfg                   # Optimized settings (pipelining, SSH caching)
│   ├── inventory/
│   │   ├── laptop.ini                # Static inventory for Tier A
│   │   └── dynamic_tofu.py           # Dynamic inventory reading OpenTofu state
│   ├── playbooks/
│   │   ├── site.yml                  # Master baseline orchestration playbook
│   │   ├── 01_bootstrap.yml          # Initial user, SSH key, and python setup
│   │   ├── 02_hardening.yml          # CIS baseline, sysctl, auditd, AppArmor
│   │   ├── 03_wireguard.yml          # Private mesh VPN deployment
│   │   ├── 04_docker.yml             # Hardened Docker Engine installation
│   │   └── 05_backup.yml             # Restic backup timer & repository setup
│   └── roles/
│       ├── baseline_common/          # NTP, packages, unattended-upgrades
│       ├── security_hardening/       # Kernel parameters, SSH config, fail2ban
│       ├── security_auditd/          # Auditd rules and system integrity
│       ├── security_apparmor/        # AppArmor profiles and enforcement
│       ├── vpn_wireguard/            # WireGuard client/server configuration
│       └── backup_restic/            # Systemd timer and snapshot automation
└── scripts/
    ├── dev-setup.sh                  # Bootstrap developer workstation prerequisites
    ├── generate-keys.sh              # Generate offline WireGuard & SSH keypairs
    └── verify-acceptance.sh          # Automated local acceptance test runner
```

---

## 7. Evolution Path: From Laptop to Bare Metal

The platform is designed so that configurations written for the laptop laboratory directly transfer to physical bare-metal servers:

1. **Uniform OS Images**: Both KVM/QEMU and Proxmox VE utilize the identical upstream Ubuntu Server and Debian Server cloud-init generic cloud images (`.qcow2`).
2. **Abstracted Ansible Roles**: Ansible roles never reference whether they are running on a virtualized laptop VM or a physical bare-metal node; they target standard Linux distributions.
3. **Decoupled IaC Modules**: The OpenTofu `cloud_init` module is shared across both environments, ensuring consistent user accounts, SSH keys, and network declarations.
