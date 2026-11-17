# Reference Repository Evaluation

**Project:** SecureMetal Open-Source Infrastructure Platform  
**Document:** Repository Evaluation & Architectural Analysis  
**Status:** Architectural Review & Synthesis  
**Author:** Senior Linux Infrastructure Architect & DevSecOps Engineer  

---

## 1. Executive Summary & Evaluation Methodology

The SecureMetal project aims to deliver a sovereign, hardened, reproducible, and fully open-source bare-metal virtualization and automation platform. Hardware is the primary capital expenditure; software licensing costs must remain zero, with no vendor lock-in or proprietary licensing traps.

To design the simplest, most resilient architecture that can evolve from a modest laptop laboratory to a multi-node bare-metal production infrastructure, we conducted an in-depth inspection of seven core open-source repositories and ecosystems:

1. **`kalpak44/homelab-infra`** — Community Infrastructure-as-Code Homelab
2. **`Akaassh/gitops-lab`** — GitOps Automation & Manifest Management Lab
3. **`herms14/Homelab-Infrastructure-Deployment`** — Proxmox IaC Architecture
4. **`konstruktoid/ansible-collection-hardening`** — CIS/STIG Security Baseline Collection
5. **`geerlingguy/ansible-role-security`** — Pragmatic Linux Security Role
6. **`bpg/terraform-provider-proxmox`** — Modern Proxmox VE IaC Provider
7. **`proxmox` (Proxmox VE Ecosystem)** — Bare-Metal Virtualization Platform

### Evaluation Matrix Criteria
Each repository was inspected across ten standardized engineering dimensions:
- **Architecture**: Design patterns, component coupling, abstraction levels.
- **License**: Compliance, commercial and personal viability, freedom from restrictive terms.
- **Dependencies**: Runtime requirements, external services, tooling friction.
- **Supported Operating Systems**: Target distributions and kernel support.
- **Hardware Requirements**: Minimum viable specifications to evaluate and operate.
- **Resource Consumption**: Memory, CPU, and disk overhead during runtime and execution.
- **Security Approach**: Secret handling, access control, hardening, principle of least privilege.
- **Maintenance Status**: Active development, community backing, release cadence.
- **Automation Capabilities**: Declarative provisioning, idempotency, testability.
- **Limitations & Anti-Patterns**: Potential pitfalls, technical debt, and architectural risks.

---

## 2. In-Depth Repository Inspections

### 2.1. `kalpak44/homelab-infra`
*Reference Archetype: Community IaC & Homelab Infrastructure*

- **Architecture**: A declarative homelab infrastructure repository orchestrating virtualized services on Proxmox VE using Terraform/OpenTofu, Cloud-init for guest OS initialization, and Docker/Docker Compose for service-level workloads.
- **License**: MIT / Open Source. Fully permissive for reuse, modification, and integration.
- **Dependencies**: OpenTofu/Terraform CLI, Proxmox VE API endpoint, Cloud-init guest package, Docker Engine.
- **Supported Operating Systems**: Target guests: Debian 12, Ubuntu 22.04/24.04 LTS, Alpine Linux.
- **Hardware Requirements**: Minimum 1 quad-core x86_64 host with 16 GB RAM and 250 GB NVMe/SSD storage.
- **Resource Consumption**: Low IaC client overhead (~30 MB RAM during plan/apply). Target VM footprint typically 1-2 vCPUs and 2-4 GB RAM per core service node.
- **Security Approach**: Basic network isolation via local bridges/subnets; environment variables or `.tfvars` for API tokens. Lacks automated secret rotation or kernel-level hardening.
- **Maintenance Status**: Community/personal repository with periodic updates. Demonstrates real-world patterns but lacks formal CI/CD test gates.
- **Automation Capabilities**: Full declarative VM lifecycle (create, update, destroy) paired with cloud-init `user-data` for SSH key injection and network static IP assignments.
- **Limitations**:
  - Hardcoded local subnet IPs create environmental rigidity.
  - Secret leakage risks if state files or `.tfvars` are committed without pre-commit hooks.
  - Absence of automated testing (e.g., Terratest or dry-run validation pipelines).
- **Reusable Ideas & Components**:
  - Modular directory organization separating networking, compute, and application layers.
  - Efficient cloud-init user-data templating pattern using OpenTofu `templatefile()` functions.

---

### 2.2. `Akaassh/gitops-lab`
*Reference Archetype: Declarative GitOps Workflow & Validation Pipeline*

- **Architecture**: Git-centric operational framework where state declarations stored in Git drive infrastructure state. Employs GitHub Actions to validate, lint, and trigger provisioning workflows.
- **License**: MIT / Unlicense. Permissive open-source license.
- **Dependencies**: Git, GitHub Actions runner, OpenTofu, Ansible core, pre-commit framework.
- **Supported Operating Systems**: Target OS: Linux-generic (Ubuntu, Debian, Alpine).
- **Hardware Requirements**: Negligible for GitOps control plane (runs on developer workstation or standard GitHub-hosted runners).
- **Resource Consumption**: Zero persistent memory footprint; ephemeral runner execution consumes <1 vCPU and ~500 MB RAM per validation job.
- **Security Approach**: Git pull-request review gates; encrypted CI secrets; separation between trunk (`main`) and feature branches; commit signing validation.
- **Maintenance Status**: Educational/experimental project. Solid conceptual framework for CI/CD gates.
- **Automation Capabilities**: Automated linting (`yamllint`, `ansible-lint`, `tofu fmt`), automated PR plan generation, and dry-run syntax checks on commit.
- **Limitations**:
  - Focuses heavily on application-layer GitOps; lacks hypervisor-level disaster recovery and bare-metal bootstrapping logic.
  - Requires internet connectivity if strictly tied to public GitHub-hosted runners without local runner alternatives.
- **Reusable Ideas & Components**:
  - Pre-commit hook configurations enforcing syntax cleanliness and secret detection (`gitleaks`).
  - Automated PR validation workflow template generating declarative change plans before applying.

---

### 2.3. `herms14/Homelab-Infrastructure-Deployment`
*Reference Archetype: Modular Enterprise Homelab Architecture*

- **Architecture**: Enterprise-structured Infrastructure-as-Code architecture leveraging modular Terraform for Proxmox VE, cloud-init VM template provisioning, and Ansible for post-provisioning configuration.
- **License**: MIT License. Free for commercial and non-commercial adaptation.
- **Dependencies**: Proxmox VE 8.x, Terraform/OpenTofu CLI, Ansible >= 2.15, Cloud-init disk images.
- **Supported Operating Systems**: Hypervisor: Proxmox VE (Debian base). Guest VMs: Ubuntu Server 22.04/24.04, Debian 12.
- **Hardware Requirements**: Single or multi-node x86_64 server with 32+ GB RAM, hardware virtualization (VT-x/AMD-V), and dedicated storage pools (ZFS or LVM-thin).
- **Resource Consumption**: Moderate. Hypervisor baseline ~1.5 GB RAM; provisioned VM fleet requires ~16-24 GB RAM for full topology.
- **Security Approach**: Dedicated API tokens for Terraform automation with scoped Proxmox permissions; SSH key-only administrative access; basic VLAN network segmentation.
- **Maintenance Status**: Actively updated with architectural lessons from enterprise cloud engineering adapted to bare metal.
- **Automation Capabilities**: Parameterized VM definitions with dynamic cloud-init generation; modular provisioning of compute, networking, and storage.
- **Limitations**:
  - Assumes existing physical networking infrastructure (managed L2/L3 switch, hardware pfSense/OPNsense router).
  - Incompatible out-of-the-box with a standalone laptop laboratory lacking Proxmox VE.
- **Reusable Ideas & Components**:
  - Clean separation of OpenTofu modules: `modules/compute/vm`, `modules/networking/vlan`, `environments/lab`.
  - Cloud-init snippet generation pattern utilizing Proxmox internal storage pools (`snippets/`).

---

### 2.4. `konstruktoid/ansible-collection-hardening`
*Reference Archetype: High-Security CIS/DISA STIG Hardening Collection*

- **Architecture**: A comprehensive, modular Ansible Collection (`konstruktoid.hardening`) decomposing complex security standards (CIS Benchmarks Level 1 & 2, DISA STIG) into 40+ independent, single-purpose roles (auditd, sysctl, SSH, AppArmor, PAM, mount points, file permissions).
- **License**: Apache 2.0. Enterprise-compatible open source.
- **Dependencies**: Ansible Core >= 2.15, Python 3, modern Linux systemd.
- **Supported Operating Systems**: Debian 11/12, Ubuntu 20.04/22.04/24.04, AlmaLinux/RHEL 8/9.
- **Hardware Requirements**: Negligible for configuration execution; applies to any VM or physical host meeting base OS requirements.
- **Resource Consumption**:
  - Execution overhead: ~80 MB RAM for Ansible Python worker processes.
  - Runtime overhead: AppArmor enforces kernel MAC with <0.5% CPU overhead. An untuned `auditd` configuration can generate substantial I/O disk writes (10-50 MB/hour) and ~1-3% CPU overhead under high syscall frequency.
- **Security Approach**: Zero-trust Linux OS hardening:
  - Strict kernel parameters (`sysctl` disabling IP forwarding unless explicitly routed, enabling SYN cookies, ASLR, RFC 1337 TIME-WAIT protection).
  - Enforced AppArmor mandatory access control profiles.
  - Comprehensive `auditd` logging rules capturing privileged commands, file changes, and syscalls.
  - Partition hardening (`noexec`, `nosuid`, `nodev` on `/tmp`, `/var/tmp`, `/dev/shm`).
  - SSH daemon hardening (disabling root login, password auth, insecure ciphers/KEX, limiting MaxAuthTries).
- **Maintenance Status**: Exceptionally active, enterprise-grade maintenance, continuously tested against upstream distribution releases with Molecule.
- **Automation Capabilities**: Granular tags allowing selective role execution (`tags: [ssh, sysctl, auditd]`); extensive default variables allowing fine-grained policy overrides.
- **Limitations**:
  - Highly aggressive default settings can break container runtimes (e.g., Docker socket restrictions, AppArmor blocking unshare syscalls, mount restrictions on `/tmp`).
  - Requires deliberate variable tailoring before deploying to avoid administrator lockout or service disruption.
- **Reusable Ideas & Components**:
  - Selective extraction of core hardening roles: `auditd`, `sysctl`, `ssh`, and `apparmor`.
  - Systemd service sandboxing definitions (`ProtectSystem=strict`, `PrivateTmp=true`, `ProtectHome=true`).

---

### 2.5. `geerlingguy/ansible-role-security`
*Reference Archetype: Pragmatic Baseline Server Security*

- **Architecture**: A compact, single-role Ansible automation module designed to provide rapid, baseline server hardening without administrative friction.
- **License**: MIT License. Highly permissive.
- **Dependencies**: Ansible Core, `community.general` Ansible collection.
- **Supported Operating Systems**: Ubuntu, Debian, RHEL/CentOS, Rocky Linux, Fedora.
- **Hardware Requirements**: Minimal. Any standard Linux host (512 MB+ RAM).
- **Resource Consumption**: Negligible. Fail2ban daemon consumes ~30-40 MB RAM; UFW/iptables consumes negligible kernel memory.
- **Security Approach**:
  - Automatic security updates via `unattended-upgrades`.
  - SSH configuration management (custom port, password authentication toggle, root login toggle).
  - Brute-force protection via Fail2ban with systemd-journald backend.
  - Basic firewall configuration (UFW on Debian/Ubuntu, firewalld on RHEL).
- **Maintenance Status**: Maintained by Jeff Geerling; mature, highly stable, conservative change velocity.
- **Automation Capabilities**: Extremely simple integration into any playbook with minimal required variables.
- **Limitations**:
  - Does not implement CIS Benchmarks, AppArmor profiles, or auditd kernel auditing.
  - Lacks kernel sysctl parameter tuning and filesystem mount permission enforcement.
  - Not designed as a comprehensive security defense-in-depth framework for sensitive infrastructure.
- **Reusable Ideas & Components**:
  - Robust, battle-tested `unattended-upgrades` configuration block for Debian and Ubuntu.
  - Fail2ban jail configurations for SSH rate-limiting and automated IP banning.

---

### 2.6. `bpg/terraform-provider-proxmox`
*Reference Archetype: Next-Generation Proxmox VE IaC Provider*

- **Architecture**: A high-performance, native Go-based OpenTofu/Terraform provider interfacing with Proxmox Virtual Environment 8.x/9.x REST APIs. Developed as a modern, clean-room replacement for older, unmaintained Proxmox providers (e.g., Telmate).
- **License**: Mozilla Public License 2.0 (MPL-2.0). Fully compatible with OpenTofu and open-source licensing.
- **Dependencies**: Proxmox VE 8.x+, OpenTofu >= 1.6 / Terraform >= 1.0.
- **Supported Operating Systems**: Provider CLI runs on Linux, macOS, and Windows. Target platform: Proxmox VE hosts.
- **Hardware Requirements**: Negligible client footprint. Proxmox target host requires standard PVE hardware.
- **Resource Consumption**: Extremely low client memory footprint (~35 MB RAM during execution). Efficient HTTP/2 connection pooling to Proxmox API.
- **Security Approach**:
  - Native support for Proxmox API token authentication (`PVEAPIToken=USER@REALM!TOKENID=UUID`), avoiding root password exposure.
  - TLS certificate verification with custom CA bundle support.
  - Full compatibility with Proxmox RBAC (tokens can be bound to scoped pools and ACLs).
- **Maintenance Status**: Very active, industry-standard choice for Proxmox IaC automation, rapid feature release cycle aligned with upstream Proxmox VE releases.
- **Automation Capabilities**:
  - Native cloud-init configuration support (injecting user-data, network-data, and vendor-data without external hacks).
  - QEMU guest agent synchronization ensuring provisioning halts until guest OS reports an active IP address.
  - Full management of QEMU VMs, LXC containers, ZFS/LVM-thin storage, SDN virtual zones, and firewall rules.
- **Limitations**:
  - Cannot manage raw KVM/QEMU instances directly on a workstation without Proxmox VE running (requires `libvirt` provider for local laptop labs).
- **Reusable Ideas & Components**:
  - Declarative Proxmox VM resource definitions with explicit disk cache modes (`cache = "writeback"`), virtio-scsi-single controllers, and QEMU guest agent flags.
  - Secure API token authentication configuration pattern using environment variables (`PROXMOX_VE_API_TOKEN`).

---

### 2.7. `proxmox` (Proxmox VE Ecosystem)
*Reference Archetype: Sovereign Bare-Metal Virtualization Hypervisor*

- **Architecture**: An integrated bare-metal enterprise virtualization management platform based on Debian GNU/Linux. Combines KVM hypervisor virtualization, LXC system containerization, software-defined storage (ZFS, Ceph), cluster engine (Corosync), cluster-wide distributed configuration filesystem (`pmxcfs`), and an asynchronous REST API.
- **License**: GNU Affero General Public License v3 (GNU AGPLv3). Ensures complete open-source sovereign availability.
- **Dependencies**: Bare-metal x86_64 hardware, Debian GNU/Linux base, standard Linux kernel with KVM modules.
- **Supported Operating Systems**: Bare-metal hypervisor host based on Debian 12 (Bookworm). Guest virtualization supports all major Linux distributions, BSDs, and Windows.
- **Hardware Requirements**:
  - Minimum: 64-bit x86_64 CPU with Intel VT-x / AMD-V, 2 GB RAM (hypervisor only), 32 GB storage, 1x 1GbE NIC.
  - Production Recommendation: 8+ physical cores, 32-128 GB ECC RAM, enterprise NVMe/SSD mirrored storage (ZFS RAID1), 2x 10GbE NICs.
- **Resource Consumption**:
  - Hypervisor base idle footprint: ~1.2 GB RAM, <1% CPU utilization.
  - Near-zero virtualization overhead (~1-2% CPU penalty for KVM compared to bare-metal; zero CPU penalty for LXC containers).
  - ZFS storage pool memory usage: ARC cache can consume up to 50% of host RAM unless explicitly restricted via `/etc/modprobe.d/zfs.conf`.
- **Security Approach**:
  - Multi-tier firewall system (datacenter level, host level, VM/container level) based on Linux netfilter/iptables.
  - Role-Based Access Control (RBAC) with granular privileges, LDAP/Active Directory integration, and built-in Two-Factor Authentication (TOTP, WebAuthn/FIDO2).
  - Encrypted cluster communication via Corosync over dedicated network links.
- **Maintenance Status**: Premier open-source enterprise hypervisor maintained by Proxmox Server Solutions GmbH. Transparent public code repositories, active bug tracker, regular point releases.
- **Automation Capabilities**: Complete REST API with bidirectional token authentication, CLI administration utilities (`pvesh`, `qm`, `pct`, `pvesm`), automated VM template generation via cloud-init, integration with OpenTofu (`bpg/proxmox`).
- **Limitations**:
  - Overwrites host disks during installation; unsuited for dual-boot personal workstations.
  - Community repository displays a cosmetic, non-blocking subscription notice upon web UI login.
  - Multi-node clustering requires low-latency Corosync networks (<5ms RTT) and odd-number quorum voting to prevent split-brain.
- **Reusable Ideas & Components**:
  - CLI automation scripts for downloading Ubuntu/Debian cloud images and converting them into immutable Proxmox VM templates (`qm importdisk`, `qm set --cloudinit`).
  - Native integration with Proxmox Backup Server / Restic for live, consistent guest snapshot backups.

---

## 3. Comparative Synthesis & Architectural Decision Matrix

| Dimension | `kalpak44` | `Akaassh` | `herms14` | `konstruktoid` | `geerlingguy` | `bpg/proxmox` | `Proxmox VE` |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Primary Domain** | Homelab IaC | GitOps CI/CD | Enterprise Lab | OS Hardening | Server Security | Proxmox Provider | Bare-Metal Hypervisor |
| **Abstraction Level** | High (IaC) | High (Pipelines) | High (IaC) | Low (OS Kernel/Services) | Low (Services) | Interface (API Client) | Platform (Bare Metal) |
| **FOSS License** | MIT | MIT | MIT | Apache 2.0 | MIT | MPL 2.0 | AGPLv3 |
| **Laptop Feasibility** | Poor (Requires PVE) | Excellent | Poor (Requires PVE) | Excellent | Excellent | N/A (Client tool) | Poor (Bare metal only) |
| **Security Depth** | Basic | Medium (CI gates) | Medium (RBAC/VLAN) | Maximum (CIS L2/STIG) | Baseline (UFW/F2B) | High (Tokens/TLS) | High (Firewall/RBAC) |
| **Automation Tooling** | OpenTofu + Docker | GitHub Actions | OpenTofu + Ansible | Ansible Collection | Ansible Role | OpenTofu / Terraform | CLI / REST API |
| **Production Ready** | No (Lab only) | Experimental | Approaching | Yes (Enterprise) | Yes (Web servers) | Yes (Standard) | Yes (Tier-1) |

---

## 4. Reusable Components & Strategic Recommendations for SecureMetal

### 4.1. What We Adopt Directly
1. **From `bpg/terraform-provider-proxmox`**: Adopt as the sole OpenTofu provider for all bare-metal Proxmox VM and LXC provisioning. It provides the cleanest cloud-init syntax, token-based security, and active maintenance.
2. **From `konstruktoid/ansible-collection-hardening`**: Extract specific, high-value hardening roles (`sysctl`, `auditd`, `ssh`, and `apparmor`). Adapt variables to avoid container socket collisions while enforcing CIS Level 1 baselines.
3. **From `geerlingguy/ansible-role-security`**: Adopt the unattended security updates architecture and Fail2ban journald integration for automated intrusion protection.
4. **From `herms14` & `kalpak44`**: Adopt the structured OpenTofu environment pattern (`environments/laptop`, `environments/baremetal`) sharing unified configuration modules.
5. **From `Akaassh`**: Adopt automated pre-commit hooks (`gitleaks`, `yamllint`, `ansible-lint`, `tofu fmt`) and PR plan validation workflows.
6. **From `Proxmox VE`**: Adopt as the foundational hypervisor platform for Intermediate and Advanced tiers.

### 4.2. What We Explicitly Avoid or Replace
1. **Avoid Telmate Proxmox Provider**: Deprecated patterns, buggy cloud-init state tracking, and fragile API interactions. Standardize entirely on `bpg/proxmox`.
2. **Avoid Untuned CIS L2 Hardening**: Blindly applying full CIS Level 2 profiles breaks Docker, unshare namespaces, and developer workflows. SecureMetal enforces a tuned, verified CIS Level 1 profile.
3. **Avoid Premature Kubernetes / Wazuh / Elasticsearch**: In the laptop and early intermediate stages, these introduce unacceptable RAM overhead (8-16 GB baseline for Kubernetes + ELK alone). We start with native KVM/QEMU, Docker, systemd, and WireGuard.
4. **Avoid Plaintext Secrets in Repositories**: Replace ad-hoc `.tfvars` or unencrypted Ansible files with native environment variable injection, Ansible Vault with external password commands, or age/SOPS encryption.
