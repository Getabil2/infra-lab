# Software Cost Analysis & Monthly Operational Cost Model

**Project:** SecureMetal Open-Source Infrastructure Platform  
**Document:** FOSS vs Proprietary Cost Analysis, Energy Modeling & TCO Projection  
**Status:** Architecture Proposal  
**Author:** Senior Linux Infrastructure Architect & DevSecOps Engineer  

---

## 1. Executive Summary & FOSS Value Proposition

The foundational thesis of the SecureMetal platform is that **capital expenditure should be invested in physical hardware ownership rather than perpetual software rental**. 

Following the acquisition of VMware by Broadcom, enterprise virtualization costs have escalated by 300% to 1200% due to the elimination of perpetual licensing, forced core-based bundle subscriptions, and the termination of the free ESXi hypervisor tier. Concurrently, HashiCorp's transition of Terraform to the Business Source License (BSL) introduced licensing ambiguity for automated platform builders.

SecureMetal delivers an enterprise-grade infrastructure stack built exclusively on free and open-source software (FOSS). The platform eliminates recurring software licenses entirely, while maintaining full commercial-use freedom, zero vendor lock-in, and total operational sovereignty.

---

## 2. Software Licensing Comparison: FOSS vs. Proprietary

The table below contrasts the SecureMetal open-source stack against industry-standard proprietary equivalents for an intermediate 16-core bare-metal deployment.

| Infrastructure Layer | SecureMetal Open-Source Stack | Open License | Proprietary / Commercial Counterpart | Proprietary Licensing Model | Annual Proprietary Cost (Est.) |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Hypervisor** | **Proxmox VE 8.x (KVM/LXC)** | GNU AGPLv3 | VMware vSphere Standard / VCF | Per Core subscription (Min 16 cores/CPU) | $800 - $3,200 / year |
| **Operating System** | **Debian 12 / Ubuntu Server** | GPL / Free | Red Hat Enterprise Linux (RHEL) | Per socket / Virtual guest subscription | $799 - $1,299 / year |
| **Infrastructure as Code** | **OpenTofu** | MPL-2.0 | Terraform Enterprise / Cloud | Per Managed Resource / Workspace tier | $240 - $2,400 / year |
| **Config Management** | **Ansible Core** | GPLv3 | Red Hat Ansible Automation Platform | Per Managed Node subscription | $1,500 - $5,000 / year |
| **Network Security / VPN** | **WireGuard (in-kernel)** | GPLv2 | Cisco AnyConnect / Palo Alto GlobalProtect | Per Concurrent User license + Appliance support| $450 - $1,200 / year |
| **Backup Engine** | **Restic** | BSD 2-Clause | Veeam Backup & Replication | Per Workload / Socket license | $400 - $1,100 / year |
| **Metrics & Dashboards** | **Prometheus + Grafana OSS** | Apache 2.0 / AGPLv3 | Datadog / New Relic | Per Host + Per Custom Metric / Month | $1,800 - $4,200 / year |
| **SIEM & Endpoint Security** | **Wazuh** | Apache 2.0 / GPL | Splunk Enterprise / CrowdStrike Falcon | Per GB Ingested or Per Endpoint / Year | $3,500 - $9,000 / year |
| **Total Annual Software License Cost**| **$0.00** | | | | **$9,489 - $28,399 / yr** |

### The "Zero Cost" Breakdown of the SecureMetal Core Stack
1. **Proxmox VE**: Distributed free of charge under the AGPLv3. The `pve-no-subscription` repository provides complete, fully functional software updates without requiring enterprise subscription keys.
2. **OpenTofu**: Completely open-source fork governed by the Linux Foundation under MPL-2.0, providing permanent immunity from commercial lockouts.
3. **Ansible**: Distributed via Debian/Ubuntu package archives with all essential collections (`ansible.posix`, `community.general`) under GPLv3.
4. **WireGuard, AppArmor, auditd**: Built directly into the upstream Linux kernel tree and base OS repositories. Zero installation cost, zero telemetry, zero per-seat licensing.
5. **Restic, Prometheus, Grafana OSS, Wazuh**: Enterprise-grade tools available as free standalone binaries and Docker images under approved OSI licenses.

---

## 3. Monthly Operational Cost Model

Because software licensing costs are **$0.00**, recurring operational expenditures are restricted strictly to:
1. **Electrical Power Consumption** (calculated against real-world electricity rates).
2. **Offsite Encrypted Cloud Storage** (for disaster recovery backups).
3. **Domain Name Registration & Dynamic DNS** (optional, for remote WireGuard endpoint routing).

---

### 3.1. Electrical Power Consumption Modeling

Electricity costs are modeled using standard commercial and residential averages:
- **Baseline Tariff**: $\$0.16 \text{ per kilowatt-hour (kWh)}$ (typical North American / European residential average).

$$\text{Monthly Energy Cost} = \left( \frac{\text{Average Power (Watts)} \times 24 \text{ hours} \times 30.5 \text{ days}}{1000} \right) \times \text{Tariff (\$/kWh)}$$

```
Monthly Hours = 24 * 30.5 = 732 hours / month
```

| Deployment Tier | Hardware Profile | Average Idle Power (W) | Typical Load Power (W) | Monthly kWh Consumed | Monthly Electricity Cost (@ $0.16/kWh) |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Tier A (Laptop Lab)** | 1x Workstation Laptop (i7-8665U) | 12 W | 28 W (Avg: 18 W) | 13.2 kWh | **$2.11 / month** |
| **Tier B (Single Server)** | 1x SFF Mini-PC / Mini Server (Ryzen 7) | 22 W | 55 W (Avg: 32 W) | 23.4 kWh | **$3.74 / month** |
| **Tier B+ (1U Rack Server)**| 1x Dell PowerEdge / Supermicro 1U | 65 W | 140 W (Avg: 90 W) | 65.9 kWh | **$10.54 / month** |
| **Tier C (3-Node Cluster)** | 3x Clustered 1U Nodes + 10G Switch | 210 W | 420 W (Avg: 280 W) | 205.0 kWh | **$32.80 / month** |

---

### 3.2. Offsite Backup Storage Modeling

Restic performs client-side AES-256 encryption before transmitting data to any S3-compatible object storage provider.

#### Storage Providers Evaluated
- **Backblaze B2**: $\$0.006 \text{ / GB / month}$ (Free egress up to 3x stored data).
- **Cloudflare R2**: $\$0.015 \text{ / GB / month}$ (Zero egress fees).
- **Wasabi Cloud Storage**: $\$0.0069 \text{ / GB / month}$ (Zero egress fees, 1 TB minimum).

#### Backup Storage Cost Projection (Backblaze B2 @ $0.006/GB)
- **Year 1 Target Storage (200 GB snapshot repository)**:
  $$200 \text{ GB} \times \$0.006 = \mathbf{\$1.20 \text{ / month}}$$
- **Year 3 Target Storage (500 GB snapshot repository)**:
  $$500 \text{ GB} \times \$0.006 = \mathbf{\$3.00 \text{ / month}}$$

---

### 3.3. Remote Access & DNS Infrastructure Costs
- **Custom Top-Level Domain (e.g., `.net`, `.org`, `.dev`)**: $\approx \$12.00 \text{ / year} = \mathbf{\$1.00 \text{ / month}}$.
- **Dynamic DNS (Cloudflare DNS API)**: **$0.00** (Free tier provides automated DDNS updates via Cloudflare API token).
- **Optional Static VPS Bastion (Tier C only)**: If the physical server sits behind a strict Carrier-Grade NAT (CGNAT) without port-forwarding capability, a low-cost \$3.50/month VPS (e.g., Hetzner Cloud or Linode) acts as a WireGuard relay. (Not required if direct UDP port forwarding or IPv6 is available).

---

## 4. Comprehensive Monthly Operational Cost Summary

| Cost Category | Tier A (Laptop Lab) | Tier B (SFF Server) | Tier B+ (1U Server) | Tier C (3-Node Cluster) |
| :--- | :--- | :--- | :--- | :--- |
| **Software Licenses** | $0.00 | $0.00 | $0.00 | $0.00 |
| **Electrical Power** | $2.11 | $3.74 | $10.54 | $32.80 |
| **Offsite Restic S3 Backup**| $0.00 (Local disk) | $1.20 (200 GB) | $1.80 (300 GB) | $4.50 (750 GB) |
| **Domain & Dynamic DNS** | $0.00 (Local IP) | $1.00 | $1.00 | $1.00 |
| **Optional VPS Relay (CGNAT)**| $0.00 | $0.00 | $0.00 | $3.50 |
| **Total Monthly Operating Cost**| **$2.11 / month** | **$5.94 / month** | **$13.34 / month** | **$41.80 / month** |

---

## 5. Total Cost of Ownership (TCO) Comparison: 1, 3, and 5 Years

This calculation compares the Total Cost of Ownership (Hardware Capital Expenditure + Operating Costs + Software Licensing) between the **SecureMetal FOSS Bare-Metal Platform** and an equivalent **Proprietary Commercial Virtualization Stack** (VMware vSphere + RHEL + Terraform Cloud + Datadog).

### Scenario: Intermediate Infrastructure (Tier B - Single Server, 16 Cores, 64 GB RAM, 2 TB Storage)

#### SecureMetal Open-Source Platform
- **Initial Hardware CapEx**: $\$650$ (Dedicated Mini-PC / SFF server, 64 GB RAM, 2x 1TB NVMe, UPS battery backup).
- **Monthly OpEx**: $\$5.94$ (Power + S3 backup + Domain).
- **Year 1 Total Cost**: $\$650 + (12 \times \$5.94) = \mathbf{\$721.28}$
- **Year 3 Total Cost**: $\$650 + (36 \times \$5.94) = \mathbf{\$863.84}$
- **Year 5 Total Cost**: $\$650 + (60 \times \$5.94) = \mathbf{\$1,006.40}$

#### Equivalent Proprietary Commercial Stack
- **Initial Hardware CapEx**: $\$650$ (Identical hardware).
- **Software Subscriptions**: $\approx \$9,500 \text{ / year}$.
- **Monthly OpEx**: $\$5.94 \text{ (Power/S3)} + \$791.66 \text{ (Software)} = \$797.60 \text{ / month}$.
- **Year 1 Total Cost**: $\$650 + (1 \times \$9,500) + \$71.28 = \mathbf{\$10,221.28}$
- **Year 3 Total Cost**: $\$650 + (3 \times \$9,500) + \$213.84 = \mathbf{\$29,363.84}$
- **Year 5 Total Cost**: $\$650 + (5 \times \$9,500) + \$356.40 = \mathbf{\$48,506.40}$

```mermaid
xychart-beta
    title "5-Year Cumulative TCO: FOSS Bare-Metal vs Proprietary Stack ($ USD)"
    x-axis ["Year 1", "Year 2", "Year 3", "Year 4", "Year 5"]
    y-axis "Cumulative Cost ($)" 0 --> 50000
    line [721, 792, 864, 935, 1006]
    line [10221, 19792, 29364, 38935, 48506]
```

### Strategic Conclusion
By leveraging open-source technologies, the SecureMetal platform reduces five-year infrastructure costs by **over 97%** (\$1,006 vs. \$48,506), reinvesting the savings entirely into physical hardware quality and operational resilience.
