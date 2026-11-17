#!/usr/bin/env bash
# ==============================================================================
# SECUREMETAL: Target Hardware Discovery Script
# Target Execution: DELL INSPIRON ONLY (Run via Live USB or Installed Linux)
# Role: Non-destructive, read-only hardware audit
# Output: dell_hardware_audit.txt
# ==============================================================================

set -o pipefail

OUTPUT_FILE="dell_hardware_audit.txt"
exec > >(tee -i "$OUTPUT_FILE")
exec 2>&1

echo "=============================================================================="
echo "SECUREMETAL HARDWARE AUDIT: TARGET DELL INSPIRON"
echo "Execution Date: $(date -u +%FT%TZ)"
echo "Host: $(hostname) | Kernel: $(uname -r)"
echo "=============================================================================="

echo -e "\n--- 1. SYSTEM CHASSIS & BIOS ---"
sudo dmidecode -s system-product-name 2>/dev/null || echo "dmidecode not available"
sudo dmidecode -s system-version 2>/dev/null
sudo dmidecode -s bios-version 2>/dev/null
sudo dmidecode -s bios-release-date 2>/dev/null
[ -d /sys/firmware/efi ] && echo "Boot Mode: UEFI" || echo "Boot Mode: Legacy BIOS"

echo -e "\n--- 2. CPU ARCHITECTURE & VIRTUALIZATION ---"
lscpu | grep -E "Model name|CPU\(s\):|Thread\(s\) per core|Core\(s\) per socket|Socket\(s\):|Virtualization:|BogoMIPS"
echo -n "Intel VT-x (vmx) Flag Count: "
grep -c -E '(vmx|svm)' /proc/cpuinfo
echo "IOMMU / VT-d Kernel Status:"
dmesg | grep -i -E "dmar|iommu" | head -n 10 || echo "No IOMMU messages in dmesg"

echo -e "\n--- 3. MEMORY TOPOLOGY (RAM) ---"
free -h
echo "Physical Memory Slots:"
sudo dmidecode --type memory 2>/dev/null | grep -E "Size:|Speed:|Type:|Locator:|Manufacturer:" || echo "dmidecode memory check requires sudo"

echo -e "\n--- 4. STORAGE CONTROLLERS & DISK HEALTH ---"
echo "Block Devices:"
lsblk -o NAME,SIZE,TYPE,FSTYPE,MOUNTPOINT,MODEL,SERIAL,TRAN
echo "Disk Space:"
df -h
echo "SMART Health Status:"
for dev in /dev/nvme*n1 /dev/sd[a-z]; do
    if [ -b "$dev" ]; then
        echo "Testing $dev:"
        sudo smartctl -H "$dev" 2>/dev/null | grep -E "SMART overall-health|SMART Health Status|result" || echo "smartctl not installed or device not supported"
    fi
done

echo -e "\n--- 5. NETWORK CONTROLLERS & IP SUBNET ---"
echo "PCI Network Controllers:"
lspci -nnk | grep -iA3 -E "net|ethernet|network|wireless"
echo "Network Links:"
ip -br link
echo "Current IPv4 Addresses & Subnet:"
ip -br addr
echo "Routing Table & Default Gateway:"
ip route
echo "DNS Resolvers (/etc/resolv.conf):"
grep "nameserver" /etc/resolv.conf

echo -e "\n--- 6. THERMALS & POWER ---"
cat /sys/class/power_supply/BAT*/capacity 2>/dev/null && echo "Battery Capacity %"
cat /sys/class/power_supply/BAT*/status 2>/dev/null && echo "Battery Status"
if [ -d /sys/class/thermal ]; then
    paste <(cat /sys/class/thermal/thermal_zone*/type) <(cat /sys/class/thermal/thermal_zone*/temp) 2>/dev/null | awk '{printf "%-25s %.1f°C\n", $1, $2/1000}'
fi

echo -e "\n=============================================================================="
echo "AUDIT COMPLETE. Report saved to: $OUTPUT_FILE"
echo "=============================================================================="
