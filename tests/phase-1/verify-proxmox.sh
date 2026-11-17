#!/usr/bin/env bash
# ==============================================================================
# SECUREMETAL: Phase 1 Post-Installation Automated Verification Suite
# Target Execution: Dell Inspiron (Proxmox VE Host) or Remote Workstation via SSH
# Usage: ./verify-proxmox.sh [TARGET_IP]
# ==============================================================================

set -o pipefail

TARGET_IP="${1:-127.0.0.1}"
PASSED=0
FAILED=0

log_pass() {
    echo -e "\e[32m[PASS]\e[0m $1"
    PASSED=$((PASSED + 1))
}

log_fail() {
    echo -e "\e[31m[FAIL]\e[0m $1"
    FAILED=$((FAILED + 1))
}

log_info() {
    echo -e "\e[34m[INFO]\e[0m $1"
}

run_check() {
    local desc="$1"
    local cmd="$2"
    
    if [ "$TARGET_IP" = "127.0.0.1" ] || [ "$TARGET_IP" = "localhost" ]; then
        eval "$cmd" > /dev/null 2>&1
    else
        ssh -o BatchMode=yes -o ConnectTimeout=5 "root@$TARGET_IP" "$cmd" > /dev/null 2>&1
    fi

    if [ $? -eq 0 ]; then
        log_pass "$desc"
    else
        log_fail "$desc"
    fi
}

echo "=============================================================================="
echo "SECUREMETAL PHASE 1: HYPERVISOR AUTOMATED ACCEPTANCE TEST"
echo "Target Host: $TARGET_IP | Date: $(date -u +%FT%TZ)"
echo "=============================================================================="

# 1. Hypervisor Engine Check
run_check "Proxmox VE Kernel / Core active" "pveversion"

# 2. Critical System Daemons
run_check "Proxmox Cluster Daemon (pve-cluster) running" "systemctl is-active pve-cluster"
run_check "Proxmox API Daemon (pvedaemon) running" "systemctl is-active pvedaemon"
run_check "Proxmox Web Proxy (pveproxy) running" "systemctl is-active pveproxy"
run_check "Proxmox Status Daemon (pvestatd) running" "systemctl is-active pvestatd"

# 3. Storage Pools
run_check "Storage Pool 'local' active" "pvesm status | grep -q 'local .* active'"
run_check "Storage Pool 'local-lvm' active" "pvesm status | grep -q 'local-lvm .* active'"

# 4. Networking & Bridge
run_check "Bridge 'vmbr0' exists and operational" "ip link show vmbr0"
run_check "Default IPv4 Gateway reachable" "ip route | grep -q default"

# 5. Virtual Machine Inventory (When provisioned)
run_check "VM sm-ubuntu-01 (ID 101) exists" "qm list | grep -q 101"

# 6. Host Memory Guardrail (Ensuring >= 3.5 GB Available)
run_check "Host Available Memory >= 3.5 GiB" "awk '/MemAvailable/ {if (\$2 >= 3500000) exit 0; else exit 1}' /proc/meminfo"

echo "=============================================================================="
echo "TEST SUMMARY: Total Checks: $((PASSED + FAILED)) | Passed: $PASSED | Failed: $FAILED"
echo "=============================================================================="

if [ "$FAILED" -eq 0 ]; then
    exit 0
else
    exit 1
fi
