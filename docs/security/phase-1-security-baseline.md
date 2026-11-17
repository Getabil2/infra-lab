# Phase 1: Security Baseline & Hardening Strategy

**Project:** SecureMetal Open-Source Infrastructure Platform  
**Document:** Hypervisor Security Posture, SSH Policy & Defense-in-Depth  
**Status:** Security Standard  
**Target:** Dell Inspiron Proxmox Host & Provisioned Guest VMs  
**Author:** Senior DevSecOps Engineer & Security Specialist  

---

## 1. Core Security Tenets for Phase 1

1. **Zero Public Management Surface**: No administrative interfaces (SSH port 22, Proxmox port 8006, VM consoles) are exposed to the public Internet.
2. **Key-Only Authentication**: Passwords for SSH are disabled on both the hypervisor and guest virtual machines; ED25519 public keys are required.
3. **No Direct Workloads on Hypervisor**: Proxmox is dedicated exclusively to virtualization; Docker, databases, and application containers run strictly inside guest VMs.
4. **No Secrets in Git**: Sensitive tokens and private keys are never committed to version control.

---

## 2. SSH Daemon Hardening Policy

The Proxmox host and guest Linux VMs enforce this baseline in `/etc/ssh/sshd_config.d/99-securemetal.conf`:

```ini
# SecureMetal SSH Hardening Configuration
Port 22
PermitRootLogin prohibit-password
PasswordAuthentication no
ChallengeResponseAuthentication no
PubkeyAuthentication yes
AuthenticationMethods publickey
X11Forwarding no
MaxAuthTries 3
ClientAliveInterval 300
ClientAliveCountMax 2
```

---

## 3. Host Firewall & Access Control

Proxmox VE includes an in-kernel firewall based on `iptables` / `ipset`:
- **Default Inbound Policy**: `DROP` on all non-whitelisted interfaces.
- **Allowed Inbound**:
  - ICMP (Ping) from internal subnet (`192.168.1.0/24`).
  - TCP port 8006 (Proxmox Web GUI) from internal subnet.
  - TCP port 22 (SSH) from internal subnet.
- **Outbound Policy**: `ACCEPT` for OS security updates and repository sync.

---

## 4. Kernel Security Tuning (`sysctl`)

Applied to the host and guest VMs in `/etc/sysctl.d/99-security-baseline.conf`:

```ini
# Network attack mitigation
net.ipv4.conf.all.rp_filter = 1
net.ipv4.conf.default.rp_filter = 1
net.ipv4.tcp_syncookies = 1
net.ipv4.conf.all.accept_source_route = 0
net.ipv4.conf.all.accept_redirects = 0
net.ipv4.conf.all.send_redirects = 0

# Address space layout randomization & memory protection
kernel.randomize_va_space = 2
kernel.kptr_restrict = 2
kernel.dmesg_restrict = 1
```
