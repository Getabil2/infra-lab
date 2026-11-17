# Phase 1: Dynamic Network Architecture & Subnet Planning

**Project:** SecureMetal Open-Source Infrastructure Platform  
**Document:** Subnet Detection, Safe IP Allocation Algorithm & Bridge Topology  
**Status:** Dynamic Planning Specification (Stage B/C)  
**Target Host:** Dell Inspiron (Proxmox VE Hypervisor Host)  
**Author:** Senior Network Engineer & Infrastructure Architect  

---

## 1. Network Philosophy: Zero Hardcoded Assumptions

> [!IMPORTANT]
> **DYNAMIC NETWORK POLICY**: SecureMetal does **NOT** assume a hardcoded `192.168.1.0/24` subnet.
> The management IP, default gateway, and DNS resolvers must be derived directly from the audited physical network discovered in Stage B.

---

## 2. Subnet Discovery & Safe IP Allocation Algorithm

### 2.1. Discovery Commands (Run on Dell Inspiron or Dev Machine on Same LAN)
```bash
# 1. Inspect current IP address and subnet mask
ip -br addr

# 2. Inspect default gateway and routing table
ip route | grep default

# 3. Inspect DNS resolver
grep "nameserver" /etc/resolv.conf
```

### 2.2. Safe Static Management IP Selection Rules
To prevent duplicate IP collisions:
1. **Identify the Default Gateway (`GW`)**: Extracted from `ip route` (e.g., `192.168.0.1`, `192.168.1.1`, `10.0.0.1`).
2. **Determine Subnet Prefix**: Typically `/24` (`255.255.255.0`).
3. **Inspect the Router's DHCP Pool Scope**:
   - *Case 1 (Standard Home Router)*: DHCP scope spans `.2` to `.100`.
     - **Safe Static Range**: **`.200` to `.220`** (Safe from DHCP lease collision).
   - *Case 2 (Broad Home Router)*: DHCP scope spans `.100` to `.254`.
     - **Safe Static Range**: **`.10` to `.50`** (Safe from DHCP lease collision).
4. **Collision Pre-Check**: Before assigning the chosen IP, ping it from the terminal to ensure zero response:
   ```bash
   ping -c 3 <PROPOSED_IP>
   # Must return: 100% packet loss (Destination Host Unreachable)
   ```

---

## 3. Parameterized Network Map

The table below provides the parameter mapping for the actual network:

| Network Role | Variable Name | Default Placeholder | Audited Field Value | Status |
| :--- | :--- | :--- | :--- | :--- |
| **Local LAN Subnet** | `LAN_SUBNET` | `192.168.1.0/24` | [Pending Stage B Audit] | **NOT VERIFIED** |
| **Default Gateway** | `LAN_GATEWAY` | `192.168.1.1` | [Pending Stage B Audit] | **NOT VERIFIED** |
| **DNS Resolvers** | `LAN_DNS` | `192.168.1.1 1.1.1.1` | [Pending Stage B Audit] | **NOT VERIFIED** |
| **Proxmox Host (vmbr0)** | `PVE_MGMT_IP` | `192.168.1.200/24` | [Derived via Algorithm] | **NOT VERIFIED** |
| **Ubuntu VM (sm-ubuntu-01)**| `VM1_IP` | `192.168.1.201/24` | [Derived via Algorithm] | **NOT VERIFIED** |
| **Debian VM (sm-debian-01)**| `VM2_IP` | `192.168.1.202/24` | [Derived via Algorithm] | **NOT VERIFIED** |

---

## 4. Physical NIC Requirements: Wired vs. Wi-Fi

```text
                               +-----------------------+
                               |     HOME ROUTER       |
                               | (Gateway & DHCP Pool) |
                               +-----------------------+
                                           |
                                           | (Physical Cat5e/Cat6 Cable)
                                           v
                             +---------------------------+
                             |    DELL INSPIRON HOST     |
                             | Physical NIC: enp* / eth* |
                             +---------------------------+
                                           |
                             +---------------------------+
                             |     Linux Bridge vmbr0    |
                             | IP: $PVE_MGMT_IP          |
                             +---------------------------+
                                           |
                      +--------------------+--------------------+
                      |                                         |
                      v                                         v
       +-----------------------------+           +-----------------------------+
       |     VM 1: sm-ubuntu-01      |           |     VM 2: sm-debian-01      |
       | IP: $VM1_IP                 |           | IP: $VM2_IP                 |
       +-----------------------------+           +-----------------------------+
```

### Wi-Fi Bridging Incompatibility
- **Rule**: Standard Linux bridge `vmbr0` cannot bridge Wi-Fi client stations due to the 802.11 3-address frame header standard.
- **Requirement**: A **Wired Ethernet connection** (onboard RJ-45 or USB 3.0 Gigabit Ethernet adapter) is mandatory for the Proxmox installation.
- **Status**: **NOT VERIFIED** (Pending user confirmation of wired adapter on Dell Inspiron).

---

## 5. Network Security & Management Exposure Rules

1. **Zero Internet Exposure**: Port 8006 (Proxmox Web GUI) and Port 22 (SSH) must strictly listen on internal LAN addresses. No router port forwarding is permitted.
2. **Access Control**: Administrative access is restricted to workstations located on the local trusted LAN subnet.
