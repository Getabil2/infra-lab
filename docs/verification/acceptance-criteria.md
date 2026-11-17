# Verification Strategy & Acceptance Criteria Matrix

**Project:** SecureMetal Open-Source Infrastructure Platform  
**Document:** System Verification Protocols, Automated Quality Gates & Acceptance Matrix  
**Status:** Architecture Proposal  
**Author:** Senior Linux Infrastructure Architect & DevSecOps Engineer  

---

## 1. Governance & Verification Mandate

> [!CRITICAL]
> **Core Mandate**: Never claim successful implementation without test evidence.
> An infrastructure component, security rule, or automation playbook is considered incomplete and unverified until its automated test suite passes, evidence logs are persisted, and the acceptance criteria are mathematically and functionally satisfied.

This framework defines the automated verification gates, security auditing protocols, and evidence artifact standards required across all phases of the SecureMetal platform.

---

## 2. Multi-Stage Verification Pipeline

The verification pipeline operates across four defensive rings:

```mermaid
flowchart TD
    Ring1["Ring 1: Static Code Analysis & Syntax\n(tofu fmt/validate, tflint, yamllint, ansible-lint, shellcheck, gitleaks)"]
    Ring2["Ring 2: Pre-Flight & Provisioning Verification\n(OpenTofu plan dry-run, Cloud-init status check, QEMU agent ping)"]
    Ring3["Ring 3: Configuration & Security Posture\n(Ansible idempotency changed=0, sysctl assertion, AppArmor status, auditd rules)"]
    Ring4["Ring 4: Runtime Defense & Disaster Drills\n(nmap zero-leak scan, WireGuard handshake, Restic restore SHA-256 drill)"]

    Ring1 --> Ring2 --> Ring3 --> Ring4
```

---

## 3. Comprehensive Acceptance Criteria Matrix

| Domain | Target Component | Verification Method | Automated Test / Command | Pass Criteria | Evidence File |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Code Quality** | OpenTofu Codebase | Static Analysis | `tofu fmt -check` && `tofu validate` | Exit code 0, 0 syntax errors | `reports/tofu-validate.log` |
| **Code Quality** | Ansible Playbooks | Linter & Best Practices| `ansible-lint -v` | 0 errors, 0 critical warnings | `reports/ansible-lint.log` |
| **Code Quality** | Shell Scripts | Shellcheck Analysis | `shellcheck scripts/*.sh` | Exit code 0, no POSIX violations | `reports/shellcheck.log` |
| **Security Gate** | Git Repository | Secret Detection | `gitleaks detect --source . -v` | 0 leaks detected | `reports/gitleaks-scan.log` |
| **Provisioning** | Cloud-init Boot | State Assertion | `cloud-init status --wait` | Status: `done` (0 errors) | `reports/cloud-init.log` |
| **Provisioning** | VM Guest Agent | API Health Check | `qm guest cmd <VMID> ping` | JSON response: `{"return": {}}`| `reports/guest-agent.log` |
| **Configuration** | Ansible Playbooks | Idempotency Verification| Run playbook 2nd time | `changed=0 unreachable=0 failed=0`| `reports/ansible-idempotency.log`|
| **Kernel Defense** | Sysctl Parameters | Value Assertions | `sysctl net.ipv4.tcp_syncookies` | Returns `net.ipv4.tcp_syncookies = 1`| `reports/sysctl-verify.log` |
| **Kernel Defense** | ASLR Memory | Value Assertion | `cat /proc/sys/kernel/randomize_va_space`| Returns `2` (Full Randomization)| `reports/aslr-verify.log` |
| **Host Defense** | AppArmor | Enforcement Audit | `sudo aa-status --json` | 0 complain, >10 enforce profiles | `reports/apparmor-audit.json` |
| **Auditing** | auditd Subsystem | Rule Inspection | `sudo auditctl -l` | Watch rules active on `/etc/sudoers` | `reports/auditd-rules.log` |
| **Network** | WireGuard Overlay | Handshake & Ping | `wg show` && `ping -c 3 10.10.10.2`| Recent handshake < 120s, 0% packet loss | `reports/wireguard-ping.log` |
| **Network** | Zero Exposed Ports| Ingress Port Audit | `nmap -sS -p- <EXTERNAL_IP>` | 0 exposed admin ports; UDP 51820 open | `reports/nmap-external-audit.log` |
| **Backup & DR** | Restic Snapshots | Repository Integrity | `restic check --read-data-subset=5%` | `no errors were found` | `reports/restic-check.log` |
| **Backup & DR** | Disaster Recovery | SHA-256 Hash Drill | `scripts/dr-restore-test.sh` | Restored checksum == Source checksum | `reports/dr-restore-drill.log` |
| **Telemetry** | Prometheus Exporters| Metrics Scrape State | `curl -s localhost:9090/api/v1/targets`| All target endpoints report `"health":"up"`| `reports/prometheus-targets.json`|

---

## 4. Standardized Evidence Report Specification

Every verification step must produce an immutable text artifact in the `reports/` directory following this mandatory schema:

```
================================================================================
SECUREMETAL VERIFICATION EVIDENCE REPORT
================================================================================
Phase ID:           Phase 2 - Linux Baseline & Security Hardening
Execution Date:     2026-11-17T23:15:00Z
Target Node:        sec-node-01 (10.10.10.2)
Target OS:          Ubuntu 24.04 LTS (Kernel 6.8.0)
Operator / Agent:   DevSecOps Automation Specialist
Verification Tool:  Ansible Idempotence & CIS Compliance Script
================================================================================

COMMAND EXECUTED:
ansible-playbook -i ansible/inventory/laptop.ini ansible/playbooks/site.yml

RAW OUTPUT / EVIDENCE:
PLAY [All Nodes: Apply Baseline Hardening & Kernel Controls] ******************
TASK [Gathering Facts] *********************************************************
ok: [sec-node-01]
TASK [security_hardening : Apply sysctl kernel security parameters] ************
ok: [sec-node-01]
TASK [security_auditd : Deploy auditd immutable rule definitions] **************
ok: [sec-node-01]
TASK [security_apparmor : Ensure AppArmor is active and enforcing] *************
ok: [sec-node-01]

PLAY RECAP *********************************************************************
sec-node-01 : ok=34   changed=0    unreachable=0    failed=0    skipped=2

================================================================================
VERIFICATION SUMMARY:
- Target Requirement: 100% Idempotent configuration management
- Actual Result:      changed=0, failed=0
- Compliance Status:  PASS
================================================================================
```

---

## 5. Security & Isolation Verification Protocols

### 5.1. Zero-Exposure Port Audit Protocol
To guarantee that no administrative interface (SSH, Proxmox Web GUI, Prometheus) is leaked to untrusted networks:
1. Run a comprehensive SYN scan against the external/public network interface of the host or VM:
   ```bash
   nmap -sS -p 1-65535 -T4 --open <EXTERNAL_IP>
   ```
2. **Acceptance Rule**:
   - If executed on the external WAN/LAN interface: **Only WireGuard UDP 51820 is permitted to be open**. Ports 22, 80, 8006, 9090, and 3000 must report `filtered` or `closed`.
   - If any management port responds on the external IP, the deployment is marked as **FAILED - SECURITY BREACH** and halted immediately.

### 5.2. Mandatory Access Control (AppArmor) Verification Protocol
1. Execute `aa-status --json` on the target system.
2. Parse JSON output to verify:
   - `apparmor` status is `enabled`.
   - `profiles_complain` is strictly `0`.
   - Profiles for critical daemons (`ntpd`, `bind9`/`unbound`, `docker-default`, `libvirtd`) are present in `profiles_enforce`.

### 5.3. Audit Trail (`auditd`) Tamper-Resistance Protocol
1. Verify audit daemon status:
   ```bash
   systemctl is-active auditd
   ```
2. Verify immutable rule status:
   ```bash
   auditctl -s | grep "enabled"
   # Must return: enabled 2 (immutable mode)
   ```
3. Test event capture:
   ```bash
   touch /etc/sudoers.d/test_audit_probe
   rm -f /etc/sudoers.d/test_audit_probe
   ausearch -f /etc/sudoers.d/test_audit_probe -ts recent
   ```
4. Verify an audit record with `type=SYSCALL` and `success=yes` is recorded in `/var/log/audit/audit.log`.

---

## 6. Disaster Recovery Verification Protocol (Restic Drill)

A backup that has never been restored is a non-existent backup. The disaster recovery protocol runs an automated weekly verification drill:

```mermaid
sequenceDiagram
    autonumber
    actor CI as Verification Runner
    participant Prod as Production Data (/var/data)
    participant Repo as Restic Encrypted Repo
    participant Sandbox as Isolated Sandbox (/tmp/dr-drill)

    CI->>Prod: Compute SHA-256 hashes of test data set
    CI->>Repo: Run restic backup of /var/data
    CI->>Repo: Execute restic check --read-data-subset=10%
    Note over CI,Repo: Cryptographic chunk index & block validation
    CI->>Sandbox: Execute restic restore latest --target /tmp/dr-drill
    CI->>Sandbox: Compute SHA-256 hashes of restored files
    CI->>CI: Compare Source Hashes vs Restored Hashes
    alt Hashes Match 100%
        CI->>CI: Record PASS in reports/dr-restore-drill.log
    else Any Mismatch or Error
        CI->>CI: Raise ALERT: DR Drill Failed!
    end
    CI->>Sandbox: Clean up temporary sandbox directory
```

- **Pass Criteria**: Restored files must match origin files with 100% SHA-256 cryptographic parity. Zero byte corruption tolerated.
