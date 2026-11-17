# Phase 1: Proxmox VE Bare-Metal Installation Runbook

**Project:** SecureMetal Open-Source Infrastructure Platform  
**Document:** Step-by-Step Operator Runbook for Physical Bare-Metal Installation  
**Status:** Approved Procedure (Execution pending Stage B discovery & human sign-off)  
**Target Machine:** Dell Inspiron Laptop  
**Author:** Senior Infrastructure Architect & Systems Administrator  

---

## 1. Pre-Installation Hardware Preparation

Before powering on the Dell Inspiron:
1. **Connect AC Power**: Plug the official Dell power adapter into the laptop. Never install a hypervisor on battery power.
2. **Connect Wired Network**: Connect a Cat5e/Cat6 Ethernet cable from your home router into the Dell Inspiron's RJ-45 Ethernet port (or verified USB Gigabit Ethernet adapter).
3. **Insert Bootable USB**: Insert the flashed Proxmox VE USB drive into a USB 3.0/Type-A port.
4. **Disconnect Other Storage**: Unplug any external backup hard drives or flash storage to eliminate any risk of accidental drive selection.

---

## 2. Booting into UEFI & Selecting the Installer

1. Power on the Dell Inspiron and immediately tap the **`F12`** key repeatedly until the **One-Time Boot Menu** appears.
2. Under **UEFI BOOT**, locate your USB drive (e.g., `UEFI: SanDisk...` or `UEFI: USB Drive, Partition 1`).
   - *(If the USB drive does not appear, enter BIOS setup by pressing `F2`, ensure **Secure Boot** is toggled to **Disabled**, and verify **USB Boot Support** is enabled).*
3. Press **Enter** to boot the Proxmox VE installer menu.
4. On the Proxmox bootloader splash screen, select:
   ```text
   Install Proxmox VE (Graphical)
   ```
5. Press **Enter**. The installer will load the Linux kernel and initialization ramdisk.

---

## 3. Screen-by-Screen Operator Instructions & Consequences

### Screen 1: End User License Agreement (EULA)
- **Visual Display**: GNU Affero General Public License v3 terms.
- **Action**: Click **I agree** at the bottom right.
- **Consequence**: Accepts the open-source license terms and proceeds to disk configuration.

---

### Screen 2: Target Harddisk & Storage Configuration
- **Visual Display**: Dropdown listing detected storage drives (`Target Harddisk`).
- **Critical Action**:
  1. Inspect the dropdown carefully. Select the internal laptop drive (e.g., `/dev/nvme0n1` or `/dev/sda`).
  2. Verify the drive capacity matches your Dell Inspiron drive (e.g., ~256 GB, ~512 GB).
  3. Click **Options**:
     - **Filesystem**: Select **`ext4`**.
     - *(Why ext4 over ZFS? As established in the low-resource architecture, standard ext4 + LVM-thin operates with zero RAM caching penalty, leaving the 12 GB RAM completely available for virtual machines).*
     - **hdsize**: Leave blank (uses entire disk) or specify custom allocation.
     - **swapsize**: Set to **`4`** (allocates 4 GB swap space).
     - **maxroot**: Set to **`30`** (allocates 30 GB for the Proxmox host root OS).
     - **minfree**: Set to **`10`** (reserves 10 GB unallocated).
     - **maxvz**: Leave blank (automatically allocates the remainder to LVM-thin `local-lvm` for VM virtual disks).
  4. Click **OK**, then click **Next**.
- **Consequence**: Specifies the target partition layout. *No data is written to disk yet.*

---

### Screen 3: Country, Time Zone & Keyboard Layout
- **Visual Display**: Geographic and localization preferences.
- **Action**:
  - **Country**: Enter `Ethiopia`.
  - **Time zone**: Select **`Africa/Addis_Ababa`** (UTC+3).
  - **Keyboard Layout**: Select `U.S. English`.
- **Action**: Click **Next**.
- **Consequence**: Configures system clock, log timestamps, and keyboard keymaps.

---

### Screen 4: Administrator Credentials & Notification Email
- **Visual Display**: Password and alert configuration.
- **Action**:
  - **Password**: Enter a complex, high-entropy password (minimum 16 characters containing letters, numbers, symbols). Record this password in your secure offline password manager.
  - **Confirm**: Re-enter password.
  - **Email**: Enter an administrative email address (e.g., `admin@securemetal.local` or your personal email). Proxmox sends automated hardware, SMART, and backup failure alerts here.
- **Action**: Click **Next**.
- **Consequence**: Sets the Linux `root` administrative password for both SSH and the Proxmox Web GUI.

---

### Screen 5: Management Network Configuration
- **Visual Display**: Network interface selection and IP assignment.
- **Action**:
  - **Management Interface**: Select your physical wired Ethernet interface (e.g., `enp2s0` or `eth0`). *Do not select the Wi-Fi card (`wlan0`).*
  - **Hostname (FQDN)**: Enter `pve-inspiron.lan` (or `pve-inspiron.local`).
  - **IP Address (CIDR)**: Enter `192.168.1.200/24` *(adjust to match your local LAN subnet)*.
  - **Gateway**: Enter `192.168.1.1` *(your home router IP)*.
  - **DNS Server**: Enter `192.168.1.1` (or `1.1.1.1`).
- **Action**: Click **Next**.
- **Consequence**: Establishes the static IP address and creates the default Linux bridge (`vmbr0`).

---

### Screen 6: Summary & Confirmation (THE APPROVAL GATE)
- **Visual Display**: Complete summary of all selected parameters:
  - Target Drive: `/dev/...` (ALL DATA WILL BE ERASED)
  - Filesystem: `ext4 (LVM-thin)`
  - Country / Timezone: `Ethiopia (Africa/Addis_Ababa)`
  - Management IP: `192.168.1.200/24`
- **Action**:
  1. Visually verify every single item on the screen.
  2. If any value is incorrect, click **Back** and fix it.
  3. Ensure the checkbox **Automatically reboot after successful installation** is **UNCHECKED** (allows you to remove the USB cleanly).
  4. Click **Install**.
- **Consequence**: **DESTRUCTIVE DISK WRITE BEGINS**. The disk partition table is written, the Debian base system is extracted, and the Proxmox packages are configured.

---

### Screen 7: Installation Progress & First Boot
- The progress bar will advance from 0% to 100% (takes approximately 4 to 8 minutes).
- Upon completion, the screen displays:
  ```text
  Installation Successful!
  Please reboot the computer and remove the installation media.
  ```
- **Action**:
  1. Remove the USB flash drive from the laptop port.
  2. Click **Reboot**.
- **First Boot Screen**: The Dell Inspiron will reboot into Debian GNU/Linux (Proxmox VE). The local console screen will display:
  ```text
  Welcome to Proxmox Virtual Environment. Please use your web browser to configure this server.
  Connect to:
      https://192.168.1.200:8006/
  ```

---

## 4. Laptop-Specific Hardware Adjustments (Lid Close Settings)

Because the target server is a laptop, closing the laptop lid by default can trigger system sleep or ACPI suspend, causing the hypervisor to freeze:

### Console Post-Boot Action
Log in as `root` on the Dell Inspiron local keyboard and run:
```bash
# TARGET: DELL INSPIRON CONSOLE (RUN DIRECTLY AFTER FIRST BOOT)
mkdir -p /etc/systemd/logind.conf.d/
cat << 'EOF' > /etc/systemd/logind.conf.d/ignore-laptop-lid.conf
[Login]
HandleLidSwitch=ignore
HandleLidSwitchExternalPower=ignore
HandleLidSwitchDocked=ignore
EOF

systemctl restart systemd-logind
```
*This ensures the laptop lid can remain closed while the Proxmox hypervisor runs 24/7 as a headless server.*
