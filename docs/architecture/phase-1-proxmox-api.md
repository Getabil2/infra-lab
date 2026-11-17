# Phase 1: Proxmox REST API & Future Automation Architecture

**Project:** SecureMetal Open-Source Infrastructure Platform  
**Document:** Proxmox VE API Specification, Token Security & Automation Readiness  
**Status:** Architecture Blueprint (Phase 1 Groundwork for Future OpenTofu Automation)  
**Author:** Senior Infrastructure Architect & DevSecOps Specialist  

---

## 1. Architectural Role of the Proxmox API

In the SecureMetal platform, the Proxmox VE REST API serves as the programmatic interface between declarative Infrastructure-as-Code (OpenTofu) and the underlying physical hypervisor:

```text
+-------------------------------------------------------------+
|                      GITHUB REPOSITORY                      |
|                Source of Truth (OpenTofu Code)              |
+-------------------------------------------------------------+
                               |
                               | Pulled to Workstation
                               v
+-------------------------------------------------------------+
|                   ADMINISTRATIVE WORKSTATION                |
|                    OpenTofu Engine / Client                 |
+-------------------------------------------------------------+
                               |
                               | HTTPS API Requests (:8006/api2/json)
                               | Header: Authorization: PVEAPIToken=...
                               v
+-------------------------------------------------------------+
|                    PROXMOX VE HYPERVISOR                    |
|             Dell Inspiron Host (192.168.1.200)              |
+-------------------------------------------------------------+
                               |
            +------------------+------------------+
            |                                     |
            v                                     v
+-----------------------+             +-----------------------+
|  VM Lifecycle (QEMU)  |             |  Storage (LVM-thin)   |
+-----------------------+             +-----------------------+
```

---

## 2. API Endpoints & Transport Security

- **Base URI**: `https://192.168.1.200:8006/api2/json`
- **Network Scope**: The API listener binds strictly to the internal management IP (`192.168.1.200`). It is never accessible from outside the local trusted network.
- **Transport Encryption**: All API calls use TLS 1.3 encryption. For Phase 1, self-signed certificates generated during Proxmox installation are pinned via certificate SHA-256 fingerprinting.

---

## 3. Authentication & Scoped API Tokens

### Why API Tokens Replace Passwords
1. **No Password Storage**: Prevents writing the hypervisor `root` password to `.env` or automation files.
2. **Granular Access Control**: Tokens are tied to specific roles (e.g., `PVEVMAdmin`, `PVEDatastoreUser`) rather than unrestricted administrative privileges.
3. **Revocability**: Tokens can be revoked immediately from the Proxmox Web GUI or CLI without changing system user accounts.

### Scoped Token Creation Procedure (Phase 1 Reference)
```bash
# TARGET: DELL INSPIRON CONSOLE / SSH
# 1. Create a dedicated automation user in the PVE realm
pveum user add terraform-prov@pve -comment "OpenTofu Automation Account"

# 2. Define a custom role with minimum required privileges
pveum role add OpenTofuProvisioner -privs "VM.Allocate VM.Clone VM.Config.CDROM VM.Config.CPU VM.Config.Disk VM.Config.HWType VM.Config.Memory VM.Config.Network VM.PowerMgmt Datastore.AllocateSpace Datastore.Audit"

# 3. Create an API token bound to this user
pveum user token add terraform-prov@pve tofu-token --privsep 1

# 4. Assign the role to the token on the cluster root path
pveum acl modify / -token "terraform-prov@pve!tofu-token" -role OpenTofuProvisioner
```

---

## 4. Phase 1 Policy: Manual Operations First

During Phase 1, automated OpenTofu runs against the API remain dormant:
- Initial templates and virtual machines are verified manually via CLI (`qm`) and Web UI.
- Automated API-driven provisioning is enabled in Phase 2 once network isolation and token scoping are fully validated.
