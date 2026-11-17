# Phase 1: Post-Installation Hypervisor Verification Runbook

**Project:** SecureMetal Open-Source Infrastructure Platform  
**Document:** Post-Boot Inspection, APT Repository Adjustment & Subsystem Validation  
**Status:** Verification Protocol (Execute strictly after physical Proxmox boot)  
**Execution Target:** Target Dell Inspiron Only (via SSH or Local Console)  
**Author:** Senior Infrastructure Architect & Systems Administrator  

---

## 1. Safety & Execution Boundary

> [!WARNING]
> **TARGET MACHINE ONLY**: The commands in this document inspect the freshly installed Proxmox VE hypervisor on the physical **Dell Inspiron**.
> **NEVER execute these commands against the development machine.**

Once the Dell Inspiron has completed installation and displays the IP address `https://192.168.1.200:8006/`, execute these validation tasks either directly from the local console or via an SSH session from your development machine:

```bash
# Connect from Development Machine to Target Dell Inspiron:
ssh root@192.168.1.200
```

---

## 2. APT Repository Reconfiguration (FOSS No-Subscription Mode)

Proxmox VE defaults to the commercial enterprise repository (`pve-enterprise`), which generates `401 Unauthorized` errors without a paid subscription key. To enable seamless, free updates from the official open-source community repository:

```bash
# ------------------------------------------------------------------------------
# TARGET: DELL INSPIRON CONSOLE ONLY
# ------------------------------------------------------------------------------

# 1. Disable the enterprise repository list
sed -i.bak "s/^deb/#deb/" /etc/apt/sources.list.d/pve-enterprise.list

# 2. Disable Ceph enterprise repository (if present)
if [ -f /etc/apt/sources.list.d/ceph.list ]; then
    sed -i.bak "s/^deb/#deb/" /etc/apt/sources.list.d/ceph.list
fi

# 3. Add the official Proxmox VE No-Subscription repository to /etc/apt/sources.list
cat << 'EOF' >> /etc/apt/sources.list

# Proxmox VE No-Subscription Repository (Free Community FOSS Updates)
deb http://download.proxmox.com/debian/pve bookworm pve-no-subscription
EOF

# 4. Refresh package indices and apply latest security updates
apt-get update
apt-get dist-upgrade -y
```

---

## 3. Comprehensive Subsystem Health Verification Script

Execute this diagnostic script directly on the Dell Inspiron to verify all hypervisor subsystems:

```bash
# ------------------------------------------------------------------------------
# TARGET: DELL INSPIRON CONSOLE ONLY
# ------------------------------------------------------------------------------

echo "=========================================================================="
echo "SECUREMETAL PHASE 1: POST-INSTALLATION HEALTH AUDIT"
echo "Host: $(hostname -f) | Date: $(date -u +%FT%TZ)"
echo "=========================================================================="

echo -e "\n[1. PROXMOX CORE VERSION & PACKAGES]"
pveversion -v

echo -e "\n[2. PROXMOX SYSTEMD CORE SERVICES]"
for svc in pvedaemon pveproxy pvestatd pve-cluster corosync; do
    printf "%-20s: %s\n" "$svc" "$(systemctl is-active $svc 2>/dev/null || echo 'not-running')"
done

echo -e "\n[3. CLUSTER & NODE STATUS]"
pvesh get /nodes

echo -e "\n[4. STORAGE POOLS STATUS]"
pvesm status

echo -e "\n[5. NETWORK INTERFACES & ROUTING]"
ip -br addr
echo "--- Routing Table ---"
ip route

echo -e "\n[6. MEMORY UTILIZATION (12 GB CONSTRAINT)]"
free -h

echo -e "\n[7. DISK USAGE & LVM-THIN POOLS]"
df -h /
echo "--- LVM Physical & Thin Pools ---"
lvs 2>/dev/null || echo "No LVM installed"

echo -e "\n[8. CPU & SYSTEM THERMALS]"
uptime
if [ -d /sys/class/thermal ]; then
    paste <(cat /sys/class/thermal/thermal_zone*/type) <(cat /sys/class/thermal/thermal_zone*/temp) | awk '{printf "%-25s %.1f°C\n", $1, $2/1000}'
fi

echo -e "\n[9. VIRTUAL GUEST INVENTORY (EXPECTED: EMPTY)]"
echo "QEMU VMs:"
qm list
echo "LXC Containers:"
pct list

echo "=========================================================================="
echo "POST-INSTALLATION AUDIT COMPLETED"
echo "=========================================================================="
```

---

## 4. Expected Subsystem Baselines (Pass / Fail Criteria)

| Subsystem | Inspected Metric | Expected Baseline Value | Verification Result |
| :--- | :--- | :--- | :--- |
| **Proxmox Kernel** | `pveversion` output | `pve-manager/8.x` or `9.x`, kernel `6.8+` | [Pending Physical Boot] |
| **System Services** | `pvedaemon`, `pveproxy`, `pvestatd` | State: `active (running)` | [Pending Physical Boot] |
| **Storage Pools** | `pvesm status` | `local` (Directory) & `local-lvm` (LVM-thin) Active | [Pending Physical Boot] |
| **Network Bridge** | `ip -br addr` | `vmbr0` UP with `192.168.1.200/24` | [Pending Physical Boot] |
| **Web GUI** | Browser navigation | `https://192.168.1.200:8006` loads login screen | [Pending Physical Boot] |
| **Memory Footprint**| `free -h` | Total: ~11.7 GiB, Used: <= 1.8 GiB, Free/Avail: >= 9.5 GiB | [Pending Physical Boot] |
| **Thermals** | Laptop CPU Temp | Idle temperature between 35°C and 55°C | [Pending Physical Boot] |
