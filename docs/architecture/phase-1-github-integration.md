# Phase 1: GitHub Infrastructure Integration Architecture

**Project:** SecureMetal Open-Source Infrastructure Platform  
**Document:** Phase 1 — GitHub Integration, Source-of-Truth Model & Bare-Metal Connectivity  
**Status:** Architectural Blueprint  
**Target Scope:** Development Machine, GitHub Ecosystem & Target Dell Inspiron  
**Author:** Senior Infrastructure Architect & DevSecOps Engineer  

---

## 1. Executive Summary & GitOps Philosophy

GitHub serves as the immutable, centralized **Single Source of Truth** for the entire SecureMetal infrastructure platform. Every configuration item—from hypervisor network templates and storage policies to cloud-init guest declarations and Ansible baseline playbooks—must originate as version-controlled code.

However, to preserve absolute operational security on bare metal, **direct push-based automated deployment from public GitHub Actions into the physical hypervisor is strictly forbidden during Phase 1**. The hypervisor lives in a private physical network, protected from unauthorized external ingress.

---

## 2. End-to-End GitHub Integration Architecture

```text
                +---------------------------------------+
                |          DEVELOPMENT MACHINE          |
                |  - Ubuntu Workstation (Antigravity)   |
                |  - Local Workspace: infra_lab/        |
                |  - Local Pre-commit Validation        |
                +---------------------------------------+
                                    |
                                    | Git Commit & Signed Push (SSH / HTTPS)
                                    v
                +---------------------------------------+
                |           GITHUB REPOSITORY           |
                |     Central Single Source of Truth    |
                |     (TillaCover-core / SecureMetal)   |
                +---------------------------------------+
                                    |
             +----------------------+----------------------+
             |                                             |
             v                                             v
+-----------------------------+               +-----------------------------+
|    GITHUB ACTIONS CI/CD     |               |     TARGET DELL INSPIRON    |
|   (GitHub-Hosted Runners)   |               |   Physical Proxmox VE 8.x   |
|-----------------------------|               |-----------------------------|
| - Markdown Linting          |               | - Standalone Bare-Metal Host|
| - YAML Syntax Validation    |               | - Read-Only Deploy Key      |
| - ShellCheck Analysis       |               | - Manual Git Pull / Fetch   |
| - Secret Scanning (Gitleaks)|               | - In-Kernel WireGuard VPN   |
| - OpenTofu / Ansible Lint   |               | - No Self-Hosted CI Runner  |
+-----------------------------+               +-----------------------------+
             |                                             |
             v                                             v
+-----------------------------+               +-----------------------------+
|   Automated Quality Gate    |               |    Proxmox VE REST API      |
|  (Pass / Fail Verification) |               |  (Internal Private Subnet)  |
+-----------------------------+               +-----------------------------+
                                                           |
                                                           v
                                              +-----------------------------+
                                              | Provisioned Virtual Fleet   |
                                              | - sm-ubuntu-01 (Active)     |
                                              | - sm-debian-01 (On-demand)  |
                                              +-----------------------------+
```

---

## 3. Current Git & Remote Assessment (Stage A Findings)

An inspection executed on the development machine revealed the following baseline state:

- **Local Git Repository**: Initialized on branch `main` in `/home/tilla/Desktop/infra_lab/`.
- **Global Git Configuration**:
  - `user.name`: `Getabil Mengistu`
  - `user.email`: `getabilmengistu888@gmail.com`
  - Git URL rewriting configured: `url.git@github.com:TillaCover-core/.insteadof=https://github.com/TillaCover-core/`
- **Remote Origin**: Not yet linked to a remote GitHub URL.
- **Local Credentials**: No active SSH keypairs in `~/.ssh/` or cached tokens.

### How to Securely Connect the Repository to GitHub
To link this repository to GitHub without exposing secrets:
1. Create a private repository named `securemetal` under your GitHub account/organization (`TillaCover-core`).
2. Generate an ED25519 SSH keypair on your development machine:
   ```bash
   # Execute strictly on DEVELOPMENT MACHINE
   ssh-keygen -t ed25519 -C "getabilmengistu888@gmail.com" -f ~/.ssh/id_ed25519_securemetal
   ```
3. Add the public key (`~/.ssh/id_ed25519_securemetal.pub`) to your GitHub account under **Settings -> SSH and GPG keys**.
4. Attach the remote repository securely:
   ```bash
   # Execute strictly on DEVELOPMENT MACHINE
   git remote add origin git@github.com:TillaCover-core/securemetal.git
   git push -u origin main
   ```
> [!IMPORTANT]
> Never enter, paste, or commit personal access tokens (PAT), raw private keys, or passwords into chat sessions, commit messages, or repository markdown files.

---

## 4. Bare-Metal to GitHub Connection Methods

Six connection mechanisms were evaluated for connecting bare-metal infrastructure to GitHub:

| Method | Mechanism | Security Posture | Phase 1 Applicability |
| :--- | :--- | :--- | :--- |
| **1. HTTPS Git Clone** | Pull via HTTPS with personal credentials | High risk of interactive token caching on host | **Rejected** |
| **2. SSH User Key** | Clones using full developer SSH identity | Grants broad read/write access to user's entire account | **Rejected** for hypervisors |
| **3. Read-Only Deploy Key** | Dedicated SSH key scoped strictly to read this repository | Zero write privileges; zero account traversal risk | **RECOMMENDED FOR PHASE 1** |
| **4. GitHub Actions Runner**| Self-hosted runner executing on Proxmox host | Extreme risk: arbitrary public PRs could execute root commands | **PERMANENTLY PROHIBITED** |
| **5. Proxmox API Integration**| Webhook/pipeline directly calling Proxmox API | Requires exposing API endpoint to internet or CI proxy | **Deferred to Phase 2+** |
| **6. OpenTofu Provider** | OpenTofu on admin workstation pushes state to PVE API | Secure: workstation bridges Git and API over private VPN | **Adopted for Future Phases** |

### Phase 1 Chosen Pattern: Read-Only Deploy Key
When configuration files or scripts need to be cloned directly onto the Dell Inspiron or guest VMs:
1. A unique, dedicated SSH keypair (`id_ed25519_pve_deploy`) is generated directly on the Dell Inspiron.
2. The public portion is registered as a **Read-Only Deploy Key** in the GitHub repository settings.
3. The Proxmox host can pull configurations on demand without write permissions and without storing interactive developer credentials.

---

## 5. Secret Prevention & Version Control Hygiene

To prevent accidental data leakage into version control:
- `.gitignore` explicitly filters out all `.env`, `*.tfvars`, `*.key`, `*.pem`, `*.id_rsa*`, and password files.
- Automated static checks in `.github/workflows/secret-scan.yml` utilize `gitleaks` to inspect every commit before merge.
- Sensitive environment configurations (such as Proxmox API tokens) are consumed exclusively via system environment variables (`PVE_API_TOKEN`) or Ansible Vault files encrypted with an out-of-band passphrase.
