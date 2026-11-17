# Phased Implementation Roadmap

**Project:** SecureMetal Open-Source Infrastructure Platform  
**Document:** Phased Engineering Roadmap & Implementation Procedures  
**Status:** Architecture Proposal  
**Author:** Senior Linux Infrastructure Architect & DevSecOps Engineer  

---

## 1. Roadmap Architecture & Safety Governance

The implementation of SecureMetal is strictly sequenced into progressive, independently verifiable phases. No subsequent phase is initiated until the preceding phase satisfies its full acceptance criteria and produces an audited evidence report.

### Strict Safety & Change Control Rules
1. **Zero Destructive Disk Operations**: Partitioning or formatting commands must never target host system drives. Virtual disk files and loop devices must be explicitly scoped.
2. **Explicit Approval Gate for Bare Metal**: Physical bare-metal server reconfiguration is permanently prohibited without explicit, written stakeholder authorization.
3. **Zero Exposed Management**: Administrative listeners (SSH, Proxmox API/web, metrics) must remain bound to private subnets or localhost.
4. **Zero Secrets in Git**: All tokens, SSH private keys, and passwords must be injected via environment variables or encrypted via Ansible Vault.
5. **Reversibility by Design**: Every change must maintain a documented, tested rollback procedure.

---

## 2. Phase Breakdown Summary

```mermaid
flowchart LR
    P0["Phase 0: Workspace & CI Gates\n(Pre-commit, Linters, Security Scanners)"]
    P1["Phase 1: Laptop Lab Provisioning\n(KVM/QEMU, Cloud-init, OpenTofu)"]
    P2["Phase 2: OS Hardening & Defense\n(Ansible, CIS L1, AppArmor, auditd)"]
    P3["Phase 3: Private WireGuard Overlay\n(Encrypted Mesh, Zero Public Ports)"]
    P4["Phase 4: Intermediate Bare Metal\n(Proxmox VE, bpg/proxmox, ZFS)"]
    P5["Phase 5: Encrypted Backups & DR\n(Restic, Snapshots, Restore Drills)"]
    P6["Phase 6: Observability & Telemetry\n(Prometheus, Grafana, Wazuh SIEM)"]

    P0 --> P1 --> P2 --> P3 --> P4 --> P5 --> P6
```

---

## 3. Detailed Phase Specifications

---

### Phase 0: Workstation Tooling & Pre-Commit Quality Gates

- **Objective**: Establish the local developer workstation environment, version control structure, and automated pre-commit quality gates to prevent syntax errors, policy violations, and credential leaks.
- **Prerequisites**:
  - Ubuntu Workstation (22.04 or 24.04 LTS).
  - Git, Python 3, `pip`, and `curl` installed on host.
- **Expected Files**:
  - `.pre-commit-config.yaml`
  - `.github/workflows/lint-and-validate.yml`
  - `ansible/ansible.cfg`
  - `scripts/dev-setup.sh`
- **Implementation Instructions**:
  1. Install workstation dependencies: OpenTofu, Ansible Core, `pre-commit`, `yamllint`, `ansible-lint`, and `gitleaks`.
  2. Configure `.pre-commit-config.yaml` with trailing whitespace, end-of-file fixer, YAML validator, `tofu_fmt`, `ansible-lint`, and `gitleaks`.
  3. Install git hooks via `pre-commit install`.
  4. Configure local Git repository with branch protection guidelines.
- **Automated Tests**:
  - Execute `pre-commit run --all-files` to verify all linters pass cleanly.
  - Run `gitleaks detect --source . --verbose` to ensure zero secrets exist in repository history.
- **Manual Verification**:
  - Verify executable versions: `tofu version`, `ansible --version`, `gitleaks version`.
  - Intentionally stage a mock secret file and verify `gitleaks` rejects the git commit.
- **Security Checks**:
  - Verify `.gitignore` explicitly excludes `.env`, `*.tfvars`, `*.pem`, `*.key`, `id_rsa*`, and `ansible_vault_password`.
- **Resource Consumption**:
  - Host RAM: ~150 MB during linting execution.
  - Host Disk: ~500 MB for Python virtualenv and binary tools.
- **Cost Implications**: $0.00.
- **Rollback Procedure**:
  - Remove `.git/hooks/pre-commit` and run `pip uninstall -y pre-commit` if hook conflicts occur.
- **Evidence Report**:
  - Log output of `pre-commit run --all-files` showing 100% passed checks stored in `reports/phase0-lint-evidence.txt`.
- **Acceptance Criteria**:
  - All repository files pass formatting and linting with zero warnings or errors.
  - Pre-commit hooks successfully block unencrypted secret commits.

---

### Phase 1: Minimal Laptop Laboratory Provisioning (Tier A)

- **Objective**: Deploy a lightweight, reproducible Linux virtual machine (`sec-node-01`) on the local Ubuntu workstation using KVM/QEMU, thin-provisioned qcow2 storage, OpenTofu, and Cloud-init.
- **Prerequisites**:
  - Phase 0 completed and verified.
  - Hardware virtualization enabled in BIOS/UEFI (`egrep -c '(vmx|svm)' /proc/cpuinfo` > 0).
  - QEMU/KVM installed (`qemu-system-x86`, `libvirt-daemon-system`).
- **Expected Files**:
  - `tofu/modules/kvm_vm/main.tf`
  - `tofu/modules/cloud_init/templates/user-data.yaml.tftpl`
  - `tofu/environments/laptop/main.tf`
  - `tofu/environments/laptop/variables.tf`
  - `tofu/environments/laptop/outputs.tf`
- **Implementation Instructions**:
  1. Download Ubuntu 24.04 Server generic cloud image to a dedicated local cache directory: `images/ubuntu-24.04-server-cloudimg-amd64.img`.
  2. Define OpenTofu configuration creating an isolated `qcow2` copy-on-write overlay disk (15 GB virtual, thin provisioned).
  3. Generate Cloud-init ISO containing `user-data` (creates administrative user `secops`, disables password authentication, adds SSH public key) and `network-data` (DHCP on `virbr0`).
  4. Execute `tofu init` and `tofu apply -auto-approve` inside `tofu/environments/laptop/`.
- **Automated Tests**:
  - OpenTofu dry-run test: `tofu plan -detailed-exitcode`.
  - SSH connectivity probe: Execute automated loop testing SSH port availability on the provisioned IP: `nc -zv -w 5 <VM_IP> 22`.
- **Manual Verification**:
  - Log into VM via SSH: `ssh -i ~/.ssh/id_ed25519 secops@<VM_IP>`.
  - Inspect Cloud-init status on guest: `cloud-init status --wait`.
- **Security Checks**:
  - Confirm password authentication is rejected: `ssh -o PubkeyAuthentication=no secops@<VM_IP>` must return `Permission denied (publickey)`.
  - Confirm root login over SSH is completely disabled.
- **Resource Consumption**:
  - Host RAM: ~2.15 GB allocated to QEMU process.
  - Host CPU: <1% idle utilization, burst to ~40% during first-boot cloud-init package updates.
  - Host Disk: 1.8 GB actual disk space used on host filesystem.
- **Cost Implications**: $0.00.
- **Rollback Procedure**:
  - Execute `tofu destroy -auto-approve` inside `tofu/environments/laptop/` to instantly release all disk and memory resources.
- **Evidence Report**:
  - Output of `virsh list --all` and `tofu output` logged to `reports/phase1-provision-evidence.txt`.
- **Acceptance Criteria**:
  - VM boots completely to login prompt within 45 seconds.
  - Cloud-init reports `status: done`.
  - Administrative user logs in with SSH key with full `sudo` privileges.

---

### Phase 2: Linux Baseline Configuration & Security Hardening

- **Objective**: Configure the provisioned Linux VM using Ansible to enforce a CIS Benchmark Level 1 aligned security posture, kernel sysctl tuning, AppArmor mandatory access control, and tamper-evident `auditd` logging.
- **Prerequisites**:
  - Phase 1 completed with accessible `sec-node-01` IP address.
  - Ansible Core >= 2.15 installed on host.
- **Expected Files**:
  - `ansible/inventory/laptop.ini`
  - `ansible/playbooks/site.yml`
  - `ansible/roles/security_hardening/tasks/main.yml`
  - `ansible/roles/security_hardening/templates/sysctl.conf.j2`
  - `ansible/roles/security_auditd/tasks/main.yml`
  - `ansible/roles/security_auditd/templates/audit.rules.j2`
  - `ansible/roles/security_apparmor/tasks/main.yml`
- **Implementation Instructions**:
  1. Define inventory file mapping `sec-node-01` with its private IP and SSH user.
  2. Implement kernel hardening role applying `/etc/sysctl.d/99-securemetal.conf` (ASLR, SYN cookies, source route blocking, RFC 1337).
  3. Implement AppArmor role ensuring `apparmor` and `apparmor-utils` are installed and all default profiles are in `enforce` mode.
  4. Implement `auditd` role deploying comprehensive audit rules capturing `/etc/passwd`, `/etc/sudoers`, privilege escalation calls, and kernel module modifications.
  5. Deploy `unattended-upgrades` with automatic reboot at 04:00 if required.
  6. Execute `ansible-playbook -i ansible/inventory/laptop.ini ansible/playbooks/site.yml`.
- **Automated Tests**:
  - Ansible Idempotence Test: Re-run the playbook and verify `changed=0 failures=0`.
  - Kernel Sysctl Verification Script: Run automated assertions on `/proc/sys/net/ipv4/tcp_syncookies` (must be `1`) and `/proc/sys/kernel/randomize_va_space` (must be `2`).
- **Manual Verification**:
  - Verify AppArmor status: `sudo aa-status` (0 profiles in complain mode, all active in enforce mode).
  - Verify auditd rules loaded: `sudo auditctl -l` (assert presence of watch rules on `/etc/sudoers`).
- **Security Checks**:
  - Trigger mock privilege event: `sudo ls /root` and verify an audit event is registered: `sudo ausearch -m USER_CMD -ts recent`.
  - Verify filesystem mount security: `/tmp` mounted with `noexec,nosuid,nodev`.
- **Resource Consumption**:
  - Guest RAM: Baseline memory usage increases by ~65 MB (total guest idle RAM ~280 MB).
  - Guest CPU: auditd adds <0.5% CPU overhead during normal activity.
- **Cost Implications**: $0.00.
- **Rollback Procedure**:
  - Execute `ansible-playbook -i ansible/inventory/laptop.ini ansible/playbooks/rollback_hardening.yml` to restore default sysctl and audit rules.
- **Evidence Report**:
  - Idempotency run log and `aa-status` output saved to `reports/phase2-hardening-evidence.txt`.
- **Acceptance Criteria**:
  - Playbook executes with zero errors and achieves 100% idempotency on second run.
  - AppArmor active in enforce mode; auditd running with immutable rules enabled.

---

### Phase 3: Private Encrypted Networking (WireGuard Overlay)

- **Objective**: Establish an in-kernel WireGuard overlay network connecting the administrator workstation and internal lab nodes, terminating all direct SSH exposure on public or external bridges.
- **Prerequisites**:
  - Phase 2 completed.
  - Linux kernel >= 5.6 on host and guest (native WireGuard support).
- **Expected Files**:
  - `ansible/roles/vpn_wireguard/tasks/main.yml`
  - `ansible/roles/vpn_wireguard/templates/wg0.conf.j2`
  - `scripts/generate-keys.sh`
- **Implementation Instructions**:
  1. Generate Curve25519 keypairs for workstation (`admin`) and lab VM (`sec-node-01`) using `wg genkey`.
  2. Configure `/etc/wireguard/wg0.conf` on `sec-node-01` with IP `10.10.10.2/24` listening on UDP 51820.
  3. Configure workstation `wg0.conf` with IP `10.10.10.1/24` targeting the peer.
  4. Bring up interfaces via `systemctl enable --now wg-quick@wg0`.
  5. Apply strict firewall rules (UFW / nftables) dropping all incoming traffic on `eth0` except UDP 51820; allow SSH strictly on interface `wg0`.
- **Automated Tests**:
  - Ping probe across encrypted tunnel: `ping -c 4 10.10.10.2`.
  - Port vulnerability scan: Execute `nmap -sS -p 22 <ETH0_IP>` and verify SSH is reported as `filtered` or `closed`.
  - Tunnel SSH test: Execute `ssh -i ~/.ssh/id_ed25519 secops@10.10.10.2` and assert successful handshake.
- **Manual Verification**:
  - Run `sudo wg show` on both peers to inspect ChaCha20-Poly1305 handshakes and byte counters.
- **Security Checks**:
  - Verify WireGuard private key permissions: `ls -la /etc/wireguard/private.key` must strictly be `0600` owned by `root:root`.
- **Resource Consumption**:
  - In-kernel memory: ~12 KB kernel buffer per active peer.
  - WireGuard crypto overhead: <1% CPU under sustained 100 Mbps traffic.
- **Cost Implications**: $0.00.
- **Rollback Procedure**:
  - Run `systemctl disable --now wg-quick@wg0` and reset UFW rules to allow management interface access: `ufw allow from 192.168.122.0/24 to any port 22`.
- **Evidence Report**:
  - Output of `wg show` and `nmap` port audit saved to `reports/phase3-wireguard-evidence.txt`.
- **Acceptance Criteria**:
  - WireGuard tunnel successfully establishes handshakes.
  - SSH access is functional over `10.10.10.2` and blocked over external interface IP.

---

### Phase 4: Intermediate Bare-Metal Deployment (Tier B - Proxmox VE)

- **Objective**: Transition infrastructure provisioning from local KVM to a dedicated bare-metal Proxmox VE 8.x host, deploying a multi-VM virtual fleet using OpenTofu (`bpg/proxmox`), ZFS storage pools, and cloud-init templates.
- **Prerequisites**:
  - Physical server hardware provisioned with Proxmox VE 8.x bare metal.
  - Proxmox API token created for OpenTofu with scoped `PVEVMAdmin` and `PVESDNAdmin` permissions.
  - Phases 0-3 validated.
- **Expected Files**:
  - `tofu/modules/proxmox_vm/main.tf`
  - `tofu/environments/server/main.tf`
  - `tofu/environments/server/variables.tf`
  - `tofu/environments/server/outputs.tf`
  - `ansible/inventory/server.ini`
- **Implementation Instructions**:
  1. Configure ZFS pool with ARC limit clamped to 6 GB in `/etc/modprobe.d/zfs.conf`.
  2. Download Ubuntu 24.04 and Debian 12 cloud images into Proxmox template storage (`local:iso`).
  3. Create immutable base templates via CLI scripts (`qm create`, `qm importdisk`, `qm template`).
  4. Configure OpenTofu with `bpg/proxmox` provider referencing Proxmox host API endpoint.
  5. Provision 4 VMs: `gw-01` (WireGuard router), `svc-01` (observability), `app-01` (hardened workload), `data-01` (storage).
  6. Apply Ansible baseline hardening playbooks across the new fleet.
- **Automated Tests**:
  - OpenTofu plan and apply validation: `tofu apply -auto-approve`.
  - QEMU Guest Agent health test: Run script asserting all VMs report IP addresses via Proxmox API: `pvesh get /nodes/{node}/qemu/{vmid}/agent/network-get-interfaces`.
- **Manual Verification**:
  - Log into Proxmox Web GUI over WireGuard tunnel (`https://10.10.10.254:8006`).
  - Verify ZFS mirror status: `zpool status rpool` (state: ONLINE, 0 errors).
- **Security Checks**:
  - Verify OpenTofu API token is stored strictly in environment variable `PROXMOX_VE_API_TOKEN` and absent from Git.
  - Verify Proxmox datacenter firewall is enabled and drops untracked inbound traffic.
- **Resource Consumption**:
  - Host RAM: 22.5 GB committed (within 32/64 GB physical capacity).
  - Storage: ~190 GB written on ZFS mirrored NVMe pool.
- **Cost Implications**:
  - Electricity: ~$3.74 - $10.54 / month. Software licenses: $0.00.
- **Rollback Procedure**:
  - Execute `tofu destroy` targeting `tofu/environments/server/`. Revert to Tier A laptop lab if bare-metal issues emerge.
- **Evidence Report**:
  - Output of `pvesh get /cluster/resources` and `zpool status` saved to `reports/phase4-proxmox-evidence.txt`.
- **Acceptance Criteria**:
  - All 4 VMs provisioned and responding over private WireGuard subnets.
  - ZFS storage pool operating in clean redundant state with LZ4 compression enabled.

---

### Phase 5: Encrypted Backups & Disaster Recovery (Restic Engine)

- **Objective**: Implement automated, client-side encrypted, deduplicated backups using Restic and systemd timers, backing up VM states and host configurations to local secondary storage and remote offsite S3 targets with verified restore procedures.
- **Prerequisites**:
  - Phase 4 deployed and operating.
  - Dedicated backup storage target (local secondary drive or Backblaze B2 S3 bucket credentials).
- **Expected Files**:
  - `ansible/roles/backup_restic/tasks/main.yml`
  - `ansible/roles/backup_restic/templates/restic-backup.sh.j2`
  - `ansible/roles/backup_restic/templates/restic-backup.service.j2`
  - `ansible/roles/backup_restic/templates/restic-backup.timer.j2`
  - `scripts/dr-restore-test.sh`
- **Implementation Instructions**:
  1. Install Restic binary on hypervisor and guest nodes.
  2. Initialize encrypted Restic repository with cryptographic key: `restic init`.
  3. Deploy automated backup script backing up `/etc`, `/var/lib/docker/volumes`, and VM disk metadata.
  4. Configure systemd timer executing nightly at 02:00 with auto-pruning (`--keep-daily 7 --keep-weekly 4 --keep-monthly 6`).
  5. Implement disaster recovery drill script restoring a test snapshot into an isolated sandbox directory.
- **Automated Tests**:
  - Snapshot validation: `restic check --read-data-subset=10%`.
  - Automated drill script `scripts/dr-restore-test.sh`: Extracts test snapshot, computes SHA-256 hashes of restored files, and asserts 100% checksum match with source.
- **Manual Verification**:
  - View snapshot catalog: `restic snapshots`.
  - Manually restore a single configuration file: `restic restore latest --target /tmp/test-restore --include /etc/network`.
- **Security Checks**:
  - Verify Restic repository password file has permissions `0400` owned by `root`.
  - Verify backup data stored on remote S3 is fully encrypted (unreadable without passphrase and keys).
- **Resource Consumption**:
  - Backup runtime: ~4-8 minutes nightly.
  - CPU: ~15% utilization of 2 cores during AES-256 chunk hashing.
  - Network: ~200-500 MB outbound delta sync.
- **Cost Implications**:
  - Offsite storage cost: ~$1.20 / month for 200 GB.
- **Rollback Procedure**:
  - Systemd timer can be stopped: `systemctl disable --now restic-backup.timer`.
- **Evidence Report**:
  - Log of `restic check` and disaster recovery drill checksum verification saved to `reports/phase5-backup-evidence.txt`.
- **Acceptance Criteria**:
  - Nightly timer completes with exit status `0`.
  - Automated restore drill successfully restores and validates file integrity with 0 checksum mismatches.

---

### Phase 6: Observability & Security Operations (Prometheus / Grafana / Wazuh)

- **Objective**: Deploy metrics telemetry and security log auditing. Deploy lightweight Prometheus and Grafana on `svc-01` (Tier B), followed by Wazuh SIEM & HIDS on Tier C for advanced host-based intrusion detection.
- **Prerequisites**:
  - Phase 4 and 5 operational with stable networking.
- **Expected Files**:
  - `ansible/roles/monitoring_prometheus/tasks/main.yml`
  - `ansible/roles/monitoring_grafana/tasks/main.yml`
  - `docker/monitoring/docker-compose.yml`
  - `docker/monitoring/prometheus/prometheus.yml`
  - `ansible/roles/security_wazuh/tasks/main.yml`
- **Implementation Instructions**:
  1. Deploy `node_exporter` systemd service across all physical and virtual nodes.
  2. Deploy Prometheus and Grafana containerized via Docker on `svc-01`.
  3. Configure Prometheus scrape targets over internal WireGuard network (`10.10.20.0/24`).
  4. Import pre-configured dashboards: Node Exporter Full, WireGuard Traffic, and System Hardening Status.
  5. (Tier C Extension): Deploy Wazuh Indexer and Manager VM; install `wazuh-agent` across all nodes forwarding `auditd` and AppArmor events.
- **Automated Tests**:
  - Prometheus target health probe: Assert all registered scrape targets report state `UP` via API query: `curl -s http://localhost:9090/api/v1/targets | grep '"health":"up"'`.
  - Alertmanager routing test: Trigger mock test alert and verify routing.
- **Manual Verification**:
  - Access Grafana dashboard via internal WireGuard tunnel: `http://10.10.20.5:3000`.
  - Verify live telemetry: CPU, memory headroom, disk I/O, and active network connections.
- **Security Checks**:
  - Ensure Grafana authentication requires strong admin credentials with anonymous access disabled (`auth.anonymous enabled = false`).
  - Verify Prometheus web API is not reachable from external network interfaces.
- **Resource Consumption**:
  - Prometheus + Grafana footprint on `svc-01`: ~1.5 GB RAM, <2% CPU.
  - Wazuh Manager footprint (Tier C only): ~4-6 GB RAM, 2 vCPUs.
- **Cost Implications**: $0.00 in software licenses.
- **Rollback Procedure**:
  - Execute `docker compose -f docker/monitoring/docker-compose.yml down` on `svc-01` to immediately release services.
- **Evidence Report**:
  - Screenshot/log of active Prometheus targets and Grafana metrics saved to `reports/phase6-observability-evidence.txt`.
- **Acceptance Criteria**:
  - All nodes report telemetry metrics with 15-second resolution.
  - Grafana renders system dashboards without dropped metrics.
