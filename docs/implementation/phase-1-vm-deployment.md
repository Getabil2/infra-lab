# Phase 1: Virtual Machine Provisioning & Validation Runbook

**Project:** SecureMetal Open-Source Infrastructure Platform  
**Document:** Cloud-Init Golden Image Deployment, Initial VM Provisioning & Verification  
**Status:** Implementation Runbook  
**Execution Target:** Target Dell Inspiron (Proxmox VE CLI / Web GUI)  
**Author:** Senior Virtualization Engineer & Linux Systems Administrator  

---

## 1. Virtual Machine Fleet Strategy & Memory Boundaries

Given the **12 GB RAM constraint** of the Dell Inspiron, virtual machine provisioning proceeds sequentially:

```text
Host Physical Memory: 12.0 GB (11.7 GiB Usable)
  ├── Proxmox Host Reserved:            ~2.5 GB
  ├── Active VM 1 (sm-ubuntu-01):       ~2.5 GB (Allocated: 2560 MB)
  ├── Host Safety Margin (Minimum):     ~4.0 GB
  └── Available for VM 2 (sm-debian-01): ~2.7 GB (Deploy ONLY after VM 1 validation)
```

1. **Step 1**: Provision and thoroughly validate **`sm-ubuntu-01`** (2 vCPUs, 2.5 GB RAM, 25 GB disk).
2. **Step 2**: Inspect actual hypervisor memory headroom using `free -h`.
3. **Step 3**: Only if free memory is $\ge 4.5\text{ GB}$, provision **`sm-debian-01`** (1 vCPU, 1.5 GB RAM, 15 GB disk).

---

## 2. Automated Cloud-Init Template Creation (On Proxmox Host)

Cloud-init enables 100% reproducible, automated VM deployment from official upstream cloud images without manual OS installers.

Execute these commands directly on the Dell Inspiron console/SSH:

```bash
# ------------------------------------------------------------------------------
# TARGET: DELL INSPIRON (PROXMOX VE HOST)
# ------------------------------------------------------------------------------

# 1. Download official Ubuntu 24.04 LTS (Noble Numbat) minimal cloud image
cd /var/lib/vz/template/iso/
wget https://cloud-images.ubuntu.com/noble/current/noble-server-cloudimg-amd64.img

# 2. Create the base VM definition (ID 9000 as Template)
qm create 9000 \
    --name ubuntu-2404-cloud-template \
    --memory 2048 \
    --cores 2 \
    --cpu host \
    --net0 virtio,bridge=vmbr0 \
    --scsihw virtio-scsi-single \
    --ostype l26 \
    --agent enabled=1

# 3. Import the cloud image disk into Proxmox LVM-thin storage pool
qm importdisk 9000 noble-server-cloudimg-amd64.img local-lvm

# 4. Attach imported disk as SCSI 0 with discard/SSD flags
qm set 9000 --scsihw virtio-scsi-single --scsi0 local-lvm:vm-9000-disk-0,discard=on,ssd=1

# 5. Attach Cloud-Init CD-ROM drive
qm set 9000 --ide2 local-lvm:cloudinit

# 6. Configure boot order and serial console
qm set 9000 --boot order=scsi0 --serial0 socket --vga serial0

# 7. Convert base VM to an immutable template
qm template 9000
echo "Template 9000 (Ubuntu 24.04 Cloud-Init) successfully created."
```

---

## 3. Provisioning Virtual Machine 1: `sm-ubuntu-01`

Clone and customize `sm-ubuntu-01` from template 9000:

```bash
# ------------------------------------------------------------------------------
# TARGET: DELL INSPIRON (PROXMOX VE HOST)
# ------------------------------------------------------------------------------

# 1. Full clone template 9000 to new VM 101
qm clone 9000 101 --name sm-ubuntu-01 --full 1

# 2. Resize virtual disk to 25 GB
qm resize 101 scsi0 25G

# 3. Configure hardware specifications
qm set 101 --cores 2 --memory 2560

# 4. Inject Cloud-Init administrative credentials
# Creates user 'secops' and injects development machine SSH public key
qm set 101 --ciuser secops
qm set 101 --sshkeys /root/.ssh/authorized_keys

# 5. Inject Network Configuration (Static IP outside DHCP scope)
qm set 101 --ipconfig0 ip=192.168.1.201/24,gw=192.168.1.1
qm set 101 --nameserver "192.168.1.1 1.1.1.1"

# 6. Start the virtual machine
qm start 101
echo "VM 101 (sm-ubuntu-01) started. Booting cloud-init..."
```

---

## 4. Virtual Machine Validation Protocol

Allow 45 seconds for cloud-init first-boot completion, then execute the validation suite:

```bash
# ------------------------------------------------------------------------------
# TARGET: DEVELOPMENT MACHINE OR PROXMOX HOST
# ------------------------------------------------------------------------------

echo "=== 1. ICMP PING TEST ==="
ping -c 3 192.168.1.201

echo "=== 2. SSH ACCESS & KEY AUTHENTICATION ==="
ssh -i ~/.ssh/id_ed25519 secops@192.168.1.201 "uname -a && uptime"

echo "=== 3. CLOUD-INIT COMPLETION STATUS ==="
ssh -i ~/.ssh/id_ed25519 secops@192.168.1.201 "cloud-init status"

echo "=== 4. DNS RESOLUTION & OUTBOUND INTERNET CONNECTIVITY ==="
ssh -i ~/.ssh/id_ed25519 secops@192.168.1.201 "curl -sI https://github.com | head -n 3"

echo "=== 5. INTERNAL DISK & MEMORY UTILIZATION ==="
ssh -i ~/.ssh/id_ed25519 secops@192.168.1.201 "df -h / && free -m"
```

### Acceptance Gates for `sm-ubuntu-01`
- [ ] Ping packet loss: **0%**.
- [ ] SSH connection succeeds without password prompt using ED25519 key.
- [ ] `cloud-init status` returns: `status: done`.
- [ ] Outbound HTTP/HTTPS query to GitHub returns `HTTP/2 200` or `HTTP/2 301`.
- [ ] RAM consumed on host for VM process is within ~2.7 GB.

---

## 5. Capacity Check: Evaluating `sm-debian-01`

Before deploying `sm-debian-01` (VM 102), check the hypervisor memory on the Dell Inspiron:

```bash
# TARGET: DELL INSPIRON CONSOLE
free -h
```

**Evaluation Formula**:
$$\text{Free Memory} = \text{Available} - \text{Safety Buffer (4.0 GB)}$$

- **If Available RAM $\ge 4.5\text{ GB}$**: Proceed with `sm-debian-01` deployment (1 vCPU, 1536 MB RAM, 15 GB disk).
- **If Available RAM $< 4.5\text{ GB}$**: **HALT DEPLOYMENT**. Retain single VM topology (`sm-ubuntu-01`) to protect hypervisor stability.
