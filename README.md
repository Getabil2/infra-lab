# SecureMetal — Open-Source Infrastructure Platform

SecureMetal is a bare-metal Linux infrastructure platform engineered with 100% free and open-source software (FOSS). The project prioritizes sovereign hardware ownership over recurring commercial subscriptions.

---

## 1. Project Overview & Environments

SecureMetal strictly delineates two physical machines:

- **Development Machine**: Workstation running Antigravity IDE and developer tooling. Manages the Git codebase, writes configurations, and runs static analysis. Unmodified at the OS/infrastructure level.
- **Target Test Server (Dell Inspiron)**: Dedicated physical laptop (Intel Core i5, 12 GB RAM) targeted for bare-metal Proxmox VE installation, virtualization labs, and security hardening.

---

## 2. Repository Architecture

```text
securemetal/
├── README.md                                          # Project overview and status
├── AGENTS.md                                          # Safety governance for AI operators
├── docs/                                              # Engineering architecture and runbooks
│   ├── architecture/                                  # Platform topology, stack & GitHub integration
│   ├── hardware/                                      # Hardware specs, calculations & Inspiron inventory
│   ├── networking/                                    # Network topology, IP plan & bridge design
│   ├── installation/                                  # Readiness, USB runbook & post-install checks
│   ├── implementation/                                # VM deployment runbooks & completion reports
│   ├── security/                                      # Baseline hardening, SSH & firewall rules
│   ├── backup/                                        # Restic and Proxmox external backup strategies
│   ├── verification/                                  # Acceptance criteria and verification reports
│   └── cost-analysis/                                 # FOSS vs proprietary TCO models
├── virtualization/
│   └── proxmox/                                       # Proxmox storage, network, and node configs
├── infrastructure/
│   ├── opentofu/                                      # Declarative IaC (modules and environments)
│   └── ansible/                                       # OS configuration management and hardening
├── networking/                                        # WireGuard and firewall configurations
├── security/                                          # CIS baselines, AppArmor & auditd rules
├── backup/                                            # Backup scripts and systemd timer templates
├── monitoring/                                        # Prometheus & Grafana configurations
├── tests/
│   └── phase-1/                                       # Automated verification scripts
└── .github/
    └── workflows/                                     # CI linting, static analysis & secret scanning
```

---

## 3. Current Status: Phase 1 (In Progress)

- **Phase 0 (Architecture & Planning)**: Complete.
- **Phase 1 (Bare-Metal Proxmox on Dell Inspiron)**:
  - Stage A: Repository and GitHub inspection (Active).
  - Stage B: Target hardware discovery on Dell Inspiron (Pending human discovery execution).
  - Stage C: Installation preparation & runbooks (Active).
  - Stage D: Manual bare-metal installation & verification (Awaiting Stage B/C approval).
# infra-lab
