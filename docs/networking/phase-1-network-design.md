# Phase 1: Network Architecture & Bridge Design (Dell Inspiron)

**Project:** SecureMetal Open-Source Infrastructure Platform  
**Document:** Network Topology, Interface Mapping, Bridge Architecture & Firewall Rules  
**Status:** Engineering Design Specification  
**Target Machine:** Dell Inspiron (Proxmox VE Hypervisor Host)  
**Author:** Senior Network Engineer & Infrastructure Architect  

---

## 1. Network Topology & Ingress Boundaries

The Phase 1 network connects the Dell Inspiron bare-metal hypervisor directly to the local trusted LAN behind the home router.

```text
                                  +-----------------------+
                                  |       INTERNET        |
                                  +-----------------------+
                                              |
                                              v
                                  +-----------------------+
                                  |   HOME ROUTER / NAT   |
                                  |   - DHCP & DNS Server |
                                  |   - IP: 192.168.1.1   |
                                  |   - Subnet: /24       |
                                  +-----------------------+
                                              |
                        +---------------------+---------------------+
                        | (Physical Cat6 Cable)                     |
                        v                                           v
         +-----------------------------+             +-----------------------------+
         |    DEVELOPMENT MACHINE      |             |    DELL INSPIRON (TARGET)   |
         |  - IP: Dynamic / DHCP       |             |  - Static Management IP     |
         |  - Access: Web GUI & SSH    |             |  - Example: 192.168.1.200   |
         +-----------------------------+             +-----------------------------+
                                                                    |
                                                     +--------------+--------------+
                                                     | Physical NIC: enp2s0 (or USB)|
                                                     | Bridge Master: vmbr0         |
                                                     +-----------------------------+
                                                                    |
                                                     +--------------+--------------+
                                                     | Linux Bridge: vmbr0         |
                                                     | (192.168.1.200/24, GW .1)   |
                                                     +-----------------------------+
                                                                    |
                                            +-----------------------+-----------------------+
                                            | (veth / virtio-net)                           | (veth / virtio-net)
                                            v                                               v
                             +-----------------------------+                 +-----------------------------+
                             |   VM 1: sm-ubuntu-01        |                 |   VM 2: sm-debian-01        |
                             |   - Static / DHCP: .201     |                 |   - (Deferred): .202        |
                             |   - SSH: port 22            |                 |   - Test / Security Lab     |
                             +-----------------------------+                 +-----------------------------+
```

---

## 2. Physical Network Interface Requirements: Wired vs. Wi-Fi

> [!CRITICAL]
> **Wi-Fi Bridging Limitation in Linux Hypervisors**:
> Standard Linux bridge interfaces (`vmbr0`) do **NOT** work reliably over standard 802.11 Wi-Fi client connections:
> - **The 3-Address Frame Limit**: The 802.11 standard uses 3 MAC addresses in client station mode (Source MAC, AP BSSID, Destination MAC). The access point drops frames originating from virtual machine MAC addresses because they do not match the single authenticated Wi-Fi station MAC.
> - **Promiscuous Mode Failure**: Most consumer Wi-Fi cards and access points reject promiscuous mode.
> 
> **Architecture Decision**:
> 1. **Primary Requirement**: The Dell Inspiron must connect via a **Physical Wired Ethernet Cable (RJ-45)**.
> 2. **Fallback Option**: If the specific Dell Inspiron chassis lacks an onboard RJ-45 port, the user must utilize a Linux-supported **USB 3.0 to Gigabit Ethernet Adapter** (e.g., Realtek RTL8153 or ASIX AX88179 chipsets, which feature native, out-of-the-box kernel drivers in Debian/Proxmox).
> 3. **Emergency Alternative (NAT/Routed)**: If wired Ethernet is completely impossible during initial boot, a routed/NAT configuration on `wlan0` must be used instead of a bridge. This requires `iptables` MASQUERADE and introduces double-NAT. *Wired Ethernet remains the mandatory baseline for Phase 1 stability.*

---

## 3. IP Addressing Plan & Parameters

*Note: The table below assumes a standard `192.168.1.0/24` home LAN subnet. If your local router uses `192.168.0.0/24` or `10.0.0.0/24`, substitute the first three octets accordingly.*

| Device / Interface | Hostname / Label | MAC Address | IP Address | Subnet Mask | Default Gateway | DNS Resolver |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Home Router** | `gateway` | Vendor Default | `192.168.1.1` | `255.255.255.0` | ISP | ISP / `1.1.1.1` |
| **Proxmox Host (vmbr0)**| `pve-inspiron` | Hardware NIC | `192.168.1.200` | `255.255.255.0` | `192.168.1.1` | `192.168.1.1`, `1.1.1.1`|
| **Ubuntu Server VM** | `sm-ubuntu-01` | Virtual VirtIO | `192.168.1.201` | `255.255.255.0` | `192.168.1.1` | `192.168.1.1`, `1.1.1.1`|
| **Debian Server VM** | `sm-debian-01` | Virtual VirtIO | `192.168.1.202` | `255.255.255.0` | `192.168.1.1` | `192.168.1.1`, `1.1.1.1`|
| **DHCP Dynamic Pool** | Router DHCP Scope| Dynamic | `.2` to `.150` | `255.255.255.0` | `192.168.1.1` | Assigned by DHCP |

### DHCP Strategy & Collision Prevention
- Proxmox and VM static IPs are placed in the **high IP range (`.200` – `.220`)**, which is located safely outside the standard home router dynamic DHCP pool (`.2` – `.150`).
- Alternatively, configure static DHCP reservations on the home router bound to the Dell Inspiron's physical MAC address.

---

## 4. Proxmox Network Configuration Template

File location on target Dell Inspiron: `/etc/network/interfaces`

```ini
# Proxmox VE network configuration for Dell Inspiron
# Loopback network interface
auto lo
iface lo inet loopback

# Physical Ethernet interface (adjust enp* name based on hardware discovery)
iface enp2s0 inet manual

# Virtual Bridge for Proxmox VE and guest VMs
auto vmbr0
iface vmbr0 inet static
	address 192.168.1.200/24
	gateway 192.168.1.1
	bridge-ports enp2s0
	bridge-stp off
	bridge-fd 0
	# Optional comments
	comment Primary LAN Bridge
```

---

## 5. Host Firewall & Management Exposure Policy

### 5.1. Strict Ingress Policy
- **Proxmox Web GUI (`https://192.168.1.200:8006`)**:
  - Bound exclusively to private LAN address (`192.168.1.200`).
  - Accessible strictly from workstations on the local subnet (`192.168.1.0/24`).
  - **Zero Public Port Forwarding**: Port 8006 must NEVER be port-forwarded on the home router.
- **SSH Daemon (`port 22`)**:
  - Bound strictly to LAN.
  - SSH root password login disabled; public-key authentication enforced.
  - Rate-limited via `fail2ban` or Proxmox built-in firewall rules.

### 5.2. Proxmox Firewall Rule Baseline (`/etc/pve/firewall/cluster.fw`)
```ini
[OPTIONS]
enable: 1

[RULES]
# Allow internal ping / ICMP
IN ACCEPT -p icmp -log nolog

# Allow management access strictly from trusted local LAN subnet
IN ACCEPT -source 192.168.1.0/24 -p tcp -dport 8006 -log nolog # Proxmox Web GUI
IN ACCEPT -source 192.168.1.0/24 -p tcp -dport 22 -log nolog   # SSH Management
IN ACCEPT -source 192.168.1.0/24 -p tcp -dport 3128 -log nolog # SPICE Proxy

# Default drop for all other inbound traffic
IN DROP -log nolog
```
