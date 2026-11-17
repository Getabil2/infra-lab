# SecureMetal — AI Agent Operating Instructions (AGENTS.md)

## 1. Machine Classification & Strict Boundary Enforcement

Every AI agent or automated operator working in this repository must strictly observe the two-machine separation:

```text
+-------------------------------------------------------------+
|                  DEVELOPMENT MACHINE                        |
| - Ubuntu Workstation running Antigravity IDE / CLI          |
| - Houses the local Git workspace repository                 |
| - ROLE: Code authoring, documentation, static linting       |
| - RESTRICTION: NEVER install hypervisors, KVM, libvirt,     |
|   or Proxmox; NEVER modify network/firewall/disks           |
+-------------------------------------------------------------+
                              |
                              | Git Push / Pull (Source of Truth)
                              v
+-------------------------------------------------------------+
|                     GITHUB REPOSITORY                       |
+-------------------------------------------------------------+
                              |
                              | Manual Pull / Controlled Provisioning
                              v
+-------------------------------------------------------------+
|                 TARGET DELL INSPIRON                        |
| - Physical Laptop (Intel Core i5, 12 GB RAM)                |
| - ROLE: The ONLY target for bare-metal Proxmox VE           |
| - RESTRICTION: Do not execute destructive operations        |
|   without explicit, verified human authorization            |
+-------------------------------------------------------------+
```

### Mandatory Target Tagging
Before executing any bash or shell command, the agent must identify and output the target execution environment:
- `[DEVELOPMENT MACHINE]`
- `[TARGET DELL INSPIRON]`
- `[GITHUB]`
- `[FUTURE PROXMOX HOST]`

If the target machine is ambiguous, **STOP AND ASK**.

---

## 2. Hard Security & Safety Rules

1. **Zero Destructive Disk Commands**: Never issue `dd`, `wipefs`, `fdisk`, `parted`, `mkfs`, or `zpool create` against unknown or unverified block devices.
2. **Zero Management Interface Exposure**: The Proxmox Web GUI (`:8006`), SSH (`:22`), and internal APIs must strictly bind to private trusted LAN / WireGuard interfaces.
3. **Zero Secrets in Version Control**: Never store plain private keys, API tokens, root passwords, or credentials in Git.
4. **Human Console Installation**: The bare-metal Proxmox installation on the Dell Inspiron is performed manually by the human operator via a verified bootable USB. The agent prepares the verified runbooks, configuration templates, and automated tests.
5. **Conservative Sizing (12 GB RAM Constraint)**:
   - Host reserve: 2–3 GB minimum.
   - Initial VM (`sm-ubuntu-01`): 2–3 GB RAM.
   - Do not deploy ZFS ARC without strict limits; prefer ext4 with LVM-thin on single-drive configurations.
   - Do not install Kubernetes, Wazuh, or heavy monitoring stacks during Phase 1.
