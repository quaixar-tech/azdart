# Development Guide — Azdart by Quaixar

Guide for adding tools, modifying modules, building, generating the bootable ISO, and installing on SSD with LUKS2 encryption.

**Current release:** Azureus v0.5.0-alpha

---

## Table of Contents

1. [Project Structure](#project-structure)
2. [Operation Modes](#operation-modes)
3. [Graphical Desktop](#graphical-desktop)
4. [LUKS2 + LVM Encryption](#luks2--lvm-encryption)
5. [Supported Filesystem Formats](#supported-filesystem-formats)
6. [Adding a Forensic Tool](#adding-a-forensic-tool)
7. [Modifying an Existing Module](#modifying-an-existing-module)
8. [Creating a New Module](#creating-a-new-module)
9. [Building & Validating](#building--validating)
10. [Version Pinning & Stability](#version-pinning--stability)
11. [Generating the Bootable ISO](#generating-the-bootable-iso)
12. [Installing on SSD with LUKS2](#installing-on-ssd-with-luks2)
13. [Post-Installation Setup](#post-installation-setup)
14. [Updating NixOS Without Losing Data](#updating-nixos-without-losing-data)
15. [Users & Access](#users--access)
16. [Audit Trail](#audit-trail)
17. [Complete Workflow Example](#complete-workflow-example)

See [DEVELOPMENT.md](DEVELOPMENT.md) for the Spanish version.

---

## Project Structure

```
azdart/
├── flake.nix              # Entry point. Defines inputs, outputs, modules, ISO
├── flake.lock             # Pinned dependency versions
├── nixos/
│   ├── base/              # Base system
│   │   ├── default.nix    #   Options azd.enable, azd.hostname
│   │   ├── boot.nix       #   Kernel, bootloader, sysctl
│   │   ├── networking.nix #   Network, firewall, airgap/controlled mode
│   │   ├── users.nix      #   Users, sudo
│   │   ├── nix-settings.nix # Flakes, sandbox, GC
│   │   └── operation-mode.nix # Forensic/repair modes with audit trail
│   ├── desktop/
│   │   └── default.nix    # XFCE, VSCodium, Firefox, fonts
│   ├── security/
│   │   └── default.nix    # AppArmor, Firejail, core dumps
│   ├── evidence/
│   │   ├── default.nix    # Storage options
│   │   ├── hashing.nix    # Auto-hasher SHA-256 with inotifywait
│   │   ├── signing.nix    # GPG signatures
│   │   └── chain-of-custody.nix  # Chain of custody
│   ├── audit/
│   │   ├── default.nix    # Audit options
│   │   ├── logging.nix    # auditd rules
│   │   ├── immutable-logs.nix  # chattr +a (immutable logs)
│   │   └── siem-export.nix     # SIEM export
│   ├── tools/             # <-- ADD TOOLS HERE
│   │   ├── default.nix    # Master module (enableAll, per-category)
│   │   ├── memory/        # YARA, Volatility
│   │   ├── disk/          # Sleuthkit, TestDisk, Foremost, ntfs3g, ddrescue
│   │   ├── network/       # Wireshark, tcpdump, ngrep
│   │   ├── malware/       # Binwalk, ClamAV, strace
│   │   ├── reversing/     # Ghidra, Radare2
│   │   ├── utilities/     # ExifTool, p7zip, jq
│   │   └── mobile/        # Mobile forensics tools
│   ├── vms/               # Forensic virtual machines
│   ├── ai/                # Local AI (Ollama, Whisper, OCR)
│   └── profiles/
│       ├── default.nix    # Default profile (enables everything)
│       └── hardware-minimal.nix  # Minimal hardware for builds
├── cli/                   # CLI tool `azd`
├── iso/
│   └── iso-config.nix     # Bootable ISO configuration
└── tests/                 # Tests
```

---

## Operation Modes

Azdart has two operation modes that control how external disks are mounted:

| Mode | Disk Mounting | Use Case |
|------|---------------|----------|
| **Forensic** (default) | Read-only (`ro,noatime,noexec`) | Evidence analysis without contamination |
| **Repair** | Read/write (`rw`) | Malware cleanup, Windows repair |

### Switching Modes

```bash
azd mode status              # View current mode
azd mode forensic            # Switch to forensic (default)
azd mode repair              # Switch to repair (requires mandatory reason)
azd mode log                 # View log of all mode changes
```

### Mounting Disks

```bash
azd mount --list             # List available disks
azd mount /dev/sda1          # Mount according to current mode
azd mount /dev/sda1 /mnt/win # Mount at specific mount point
azd mount --rw /dev/sda1     # Force read/write (logged)
```

### Mode Change Security

- Switching to **repair** mode requires a **mandatory reason**
- Every mode change is recorded in `/var/log/azd/audit.log`
- The log is **append-only** (`chattr +a`) — cannot be deleted or modified
- Records: UTC date/time, user, previous mode, new mode, reason
- Cancelled attempts are also recorded
- Also sent to `journald` as backup

Audit log example:
```
[2025-02-07T15:30:00Z] USER=azd ACTION=MODE_CHANGE FROM=forensic TO=repair REASON=Malware cleanup case 2025-001
[2025-02-07T15:30:05Z] USER=azd ACTION=MOUNT_RW DEVICE=/dev/sda1 MOUNTPOINT=/mnt/evidence
[2025-02-07T15:30:05Z] USER=azd ACTION=DEVICE_HASH DEVICE=/dev/sda1 SHA256=a1b2c3d4...
[2025-02-07T16:00:00Z] USER=azd ACTION=MODE_CHANGE FROM=repair TO=forensic REASON=user_request
```

---

## Graphical Desktop

Azdart includes an XFCE desktop with the following applications:

| Application | Purpose |
|-------------|---------|
| **VSCodium** | Editor/IDE (VS Code without telemetry) |
| **Firefox ESR** | Browser (for CyberChef, local docs) |
| **Tor Browser** | Anonymous browsing (Tor network) |
| **Thunar** | File manager |
| **xfce4-terminal** | Terminal |
| **xfce4-screenshooter** | Screenshots (evidence documentation) |
| **Evince** | PDF viewer (reports) |
| **Feh** | Image viewer (evidence photos) |
| **Mousepad** | Lightweight text editor |

To disable the desktop (terminal-only mode):
```nix
# nixos/profiles/default.nix
azd.desktop.enable = false;
```

---

## LUKS2 + LVM Encryption

Azdart's disk is encrypted **by default** with LUKS2 and uses **LVM** inside the encrypted container to separate the OS from user data. This guarantees:

- **Windows cannot see the disk** — it appears as "unformatted" or "not initialized"
- **Without the key, data is inaccessible**
- **Protects evidence** in case of theft or loss
- **Complies with regulations** for data protection (GDPR, chain of custody)
- **OS and data are separate** — update/reinstall NixOS without losing cases, GPG keys, or configs

### How It Works

```
SSD with LUKS2 + LVM (120GB example):
┌──────────────────────────────────────────────────────┐
│ Partition 1 (512MB, FAT32, label: AZDART_BOOT)      │ ← /boot (EFI)
│ Partition 2 (LUKS2, label: AZDART_LUKS)             │ ← Encrypted
│   └── LVM Volume Group: azdart                      │
│       ├── LV: system  (40GB, ext4, AZDART_SYSTEM)   │ ← /
│       ├── LV: swap    (8GB, AZDART_SWAP)            │ ← swap
│       └── LV: persist (rest, ext4, AZDART_PERSIST)  │ ← /persist
└──────────────────────────────────────────────────────┘
```

**What each volume contains:**

| Volume | Mount | Content |
|--------|-------|---------|
| **system** | `/` | NixOS, /nix/store, system binaries |
| **persist** | `/persist` | Cases, GPG keys, SSH keys, configs, audit logs |
| **swap** | swap | Encrypted swap space |

What Windows sees when the SSD is connected:
```
Disk 2 — 120 GB
├── Partition 1: EFI System (512 MB) — FAT32 format
└── Partition 2: Unformatted / Not recognized (~119 GB)
```

**Windows cannot read the encrypted partition.** It only sees the EFI partition, which contains no sensitive data.

### Booting Azdart

When powering on the PC with the Azdart SSD, the system asks for the **decryption passphrase** before booting:

```
Please enter passphrase for disk AZDART_LUKS (azd-crypt):
█
```

After entering the passphrase, LUKS2 is unlocked, LVM activates automatically, and NixOS boots. Without the correct passphrase, the system won't boot and the data remains inaccessible.

### Why LVM over LUKS2

- **Single passphrase** — One LUKS2 password unlocks everything. LVM is inside, invisible to the user.
- **Separate OS from data** — Reinstall NixOS (wipe `system` LV) without touching `persist`.
- **Labels, not device paths** — No `/dev/sda1` headaches. Use `/dev/azdart/system`, `/dev/azdart/persist`.
- **Flexible** — Resize volumes inside the encrypted container if needed.
- **Industry standard** — Used by RHEL, Fedora, and security-focused distributions.

---

## Supported Filesystem Formats

Azdart can mount and analyze evidence from multiple filesystem formats. In **forensic mode**, all external disks mount **read-only** (`ro,noatime,noexec`) to preserve evidence integrity.

Module: `nixos/tools/disk/default.nix`

### Partition Schemes

| Scheme | Tool | Description |
|--------|------|-------------|
| GPT | `gptfdisk`, `parted` | GUID Partition Table (modern UEFI systems) |
| MBR/DOS | `parted`, `sleuthkit` | Master Boot Record (legacy BIOS systems) |
| APM | `sleuthkit` | Apple Partition Map (legacy macOS) |
| LVM | `lvm2` | Logical Volume Manager (Linux, inside LUKS) |
| LUKS/LUKS2 | `cryptsetup` | Linux encrypted containers |

### Filesystem Formats

| Format | Package | Read | Write | Common Source |
|--------|---------|:----:|:-----:|---------------|
| NTFS | `ntfs3g` | Yes | Yes | Windows 7/8/10/11 drives |
| FAT12/16/32 | `dosfstools` | Yes | Yes | USB drives, EFI partitions, old Windows |
| exFAT | `exfatprogs` | Yes | Yes | USB drives > 32GB, SD cards, cameras |
| ext2/3/4 | `e2fsprogs` | Yes | Yes | Linux drives |
| Btrfs | `btrfs-progs` | Yes | Yes | Fedora, openSUSE, NAS (Synology) |
| XFS | `xfsprogs` | Yes | Yes | RHEL, CentOS, enterprise servers |
| HFS+ | kernel `hfsplus` | Yes | No | macOS (pre-High Sierra, pre-2017) |
| APFS | — | No | No | macOS 10.13+ (not supported natively in Linux) |
| SquashFS | `squashfsTools` | Yes | No | Live ISOs, container images, snap packages |
| ISO 9660 | kernel | Yes | No | CD/DVD images, optical media |
| UDF | `udftools` | Yes | Yes | Blu-ray, DVD-RW, large optical media |
| swap | kernel | N/A | N/A | Linux swap partitions (recoverable data) |

### Forensic Mount Options

```bash
# Default forensic mount (any filesystem)
azd mount /dev/sdb1                    # ro,noatime,noexec

# NTFS with system files visible
mount -o ro,noatime,noexec,show_sys_files /dev/sdb1 /mnt/evidence

# XFS without journal replay (prevents modification)
mount -o ro,noatime,noexec,norecovery /dev/sdb1 /mnt/evidence

# Btrfs without journal replay
mount -o ro,noatime,noexec,nologreplay /dev/sdb1 /mnt/evidence

# ext3/4 without journal replay
mount -o ro,noatime,noexec,noload /dev/sdb1 /mnt/evidence

# HFS+ (read-only always for forensic)
mount -t hfsplus -o ro,noatime,noexec /dev/sdb2 /mnt/evidence

# Raw disk image (from dd/ddrescue)
mount -o ro,noatime,noexec,loop /path/to/image.dd /mnt/evidence
```

### Analysis Tools

These tools analyze filesystem structures at a low level, independent of mount:

| Tool | Capabilities | Analyzed Formats |
|------|-------------|-----------------|
| `sleuthkit` | Timeline, deleted files, metadata, inode analysis | NTFS, FAT, ext2/3/4, HFS+, ISO9660, UFS |
| `testdisk` | Partition recovery, boot sector repair | GPT, MBR, NTFS, FAT, ext, HFS+ |
| `foremost` | File carving from raw images | Any (format-independent, signature-based) |
| `ddrescue` | Forensic disk imaging with error recovery | Any (block-level, format-independent) |

### Limitations

| Format | Limitation |
|--------|-----------|
| APFS | No native Linux support. Use a macOS VM or commercial tools for APFS evidence. |
| BitLocker | Requires the recovery key or password. Use `dislocker` (not included by default). |
| FileVault 2 | HFS+ encrypted with CoreStorage. Requires the recovery key and `libfvde`. |
| ReFS | Microsoft Resilient FS. Minimal Linux support, use Windows VM for analysis. |
| ZFS | Available in NixOS but requires separate configuration due to CDDL license. |

### Adding a New Filesystem

To add support for a new filesystem, add its userspace package to `nixos/tools/disk/default.nix`:

```nix
environment.systemPackages = with pkgs; [
  new-fs-tools      # Description
];
```

If the filesystem requires a kernel module, add it to `nixos/base/boot.nix`:

```nix
boot.initrd.availableKernelModules = [
  # ... existing modules ...
  "new_fs_module"
];
```

---

## Adding a Forensic Tool

### Step 1: Verify the package exists in nixpkgs

```bash
nix search nixpkgs#package-name

# Examples:
nix search nixpkgs#volatility
nix search nixpkgs#hashcat
nix search nixpkgs#zeek
```

If the package doesn't appear, try alternative names:
```bash
nix search nixpkgs#python3Packages.volatility3
nix search nixpkgs#whisper-cpp
```

### Step 2: Identify the category

| Category    | File                              | Tool Type                        |
|-------------|-----------------------------------|----------------------------------|
| memory      | `nixos/tools/memory/default.nix`  | RAM memory analysis              |
| disk        | `nixos/tools/disk/default.nix`    | Disk/image analysis              |
| network     | `nixos/tools/network/default.nix` | Network/capture analysis         |
| malware     | `nixos/tools/malware/default.nix` | Malware detection                |
| reversing   | `nixos/tools/reversing/default.nix`| Reverse engineering             |
| utilities   | `nixos/tools/utilities/default.nix`| General utilities               |
| mobile      | `nixos/tools/mobile/default.nix`  | Mobile forensics                 |

### Step 3: Edit the category file

Example: add `hashcat` to the `utilities` category:

```nix
# nixos/tools/utilities/default.nix
environment.systemPackages = with pkgs; [
  exiftool
  p7zip
  jq
  file
  hashcat        # <-- ADD HERE
];
```

### Step 4: Build and validate

```bash
git add -A
nix flake check
```

If it passes, the package is valid. If it fails, the package name is incorrect in nixpkgs.

### Step 5: Update PACKAGING_STATUS.md

Move the tool from "Need verification" to "Confirmed available".

---

## Modifying an Existing Module

### Example: Change the default network mode

Edit `nixos/profiles/default.nix`:

```nix
azd = {
  network.mode = "airgap";  # Change from "controlled" to "airgap"
};
```

### Example: Enable VMs by default

```nix
azd = {
  vms.enable = true;   # Requires KVM/QEMU
};
```

### Example: Add an audit rule

Edit `nixos/audit/logging.nix` and add a rule to the `security.auditd.rules` block:

```nix
"-w /path/to/monitor -p rwxa -k my_label"
```

After each change:
```bash
git add -A
nix flake check
```

---

## Creating a New Module

### Step 1: Create the directory and file

```bash
mkdir -p nixos/my-module
```

Create `nixos/my-module/default.nix`:

```nix
{ config, lib, pkgs, ... }:

with lib;

let
  cfg = config.azd.myModule;
in {
  options.azd.myModule = {
    enable = mkEnableOption "my new module";

    myOption = mkOption {
      type = types.str;
      default = "default-value";
      description = "Option description";
    };
  };

  config = mkIf cfg.enable {
    environment.systemPackages = with pkgs; [
      # packages here
    ];
  };
}
```

### Step 2: Register in flake.nix

Add to the `nixosModules` block:

```nix
nixosModules = {
  # ... existing modules ...
  azd-my-module = import ./nixos/my-module;
};
```

And to the `nixosConfigurations.azdart` and `azd-iso` blocks:

```nix
modules = [
  # ... existing modules ...
  self.nixosModules.azd-my-module
];
```

### Step 3: Enable in the default profile

Edit `nixos/profiles/default.nix`:

```nix
azd = {
  myModule.enable = true;
};
```

### Step 4: Validate

```bash
git add -A
nix flake check
```

---

## Building & Validating

### Build only the CLI

```bash
nix build .#azd-cli
./result/bin/azd --help
```

### Validate all modules (without building the ISO)

```bash
nix flake check
```

This verifies:
- Syntax of all NixOS modules
- Referenced packages exist
- No option conflicts
- CLI compiles correctly

### Validate a specific module

```bash
nix eval .#nixosConfigurations.azdart.config.azd.tools.disk.enable
```

---

## Version Pinning & Stability

Azdart is a forensic distribution. Every package, every library, every kernel module must be identical across builds. This is achieved through Nix flakes, which pin the entire dependency tree to exact commit hashes.

### How It Works

```
flake.nix   →  Declares WHICH branch to track (e.g. nixos-24.05)
flake.lock  →  Pins the EXACT commit hash of every dependency
```

Two developers building the same `flake.lock` get **bit-for-bit identical packages**. This is what makes Azdart forensically reproducible.

### What Controls the Versions

| What | File | Current Value |
|------|------|---------------|
| NixOS base branch | `flake.nix` line 5 | `nixos-24.05` (stable) |
| Exact nixpkgs commit | `flake.lock` node `nixpkgs_2` | Pinned hash (auto-generated) |
| home-manager branch | `flake.nix` line 13 | `release-24.05` |
| impermanence | `flake.nix` line 8 | Latest (pinned in lock) |
| Azdart version string | `cli/azd` line 5 | `0.5.0` |
| ISO filename | `iso/iso-config.nix` line 9 | `azdart-azureus-0.5.0-alpha.iso` |

### Dependency Isolation

All flake inputs use `follows = "nixpkgs"` to ensure a single nixpkgs source:

```nix
inputs = {
  nixpkgs.url = "github:NixOS/nixpkgs/nixos-24.05";

  impermanence = {
    url = "github:nix-community/impermanence";
    inputs.nixpkgs.follows = "nixpkgs";       # uses our pinned nixpkgs
  };

  home-manager = {
    url = "github:nix-community/home-manager/release-24.05";
    inputs.nixpkgs.follows = "nixpkgs";        # uses our pinned nixpkgs
  };
};
```

Without `follows`, each dependency would bring its own nixpkgs version, mixing package versions across the system.

### Updating Packages (Minor Update)

To pull the latest security patches within the same `nixos-24.05` branch:

```bash
nix flake lock --update-input nixpkgs
git diff flake.lock
nix build .#iso
```

This updates `flake.lock` to the newest commit on `nixos-24.05`. The branch itself only receives security fixes and bug patches — no breaking changes.

### Upgrading to a New NixOS Release (Major Update)

To move from `nixos-24.05` to `nixos-24.11`:

1. Edit `flake.nix`:
```nix
nixpkgs.url = "github:NixOS/nixpkgs/nixos-24.11";
```

2. Update home-manager to match:
```nix
home-manager.url = "github:nix-community/home-manager/release-24.11";
```

3. Regenerate the lock and build:
```bash
nix flake lock --update-input nixpkgs --update-input home-manager
nix build .#iso
```

4. Test thoroughly, then commit both `flake.nix` and `flake.lock`.

### Pinning to an Exact Commit (Maximum Stability)

For maximum control, pin nixpkgs to a specific commit instead of a branch:

```nix
nixpkgs.url = "github:NixOS/nixpkgs/b134951a4c9f3c995fd7be05f3243f8ecd65d798";
```

With this, even `nix flake update` cannot change the version. You must manually update the commit hash.

### Regenerating flake.lock

After modifying `flake.nix` inputs, regenerate the lock file:

```bash
nix flake lock
```

In Docker (from Windows):

```bash
docker run -it --rm --dns 8.8.8.8 -v "D:/path/to/azdart:/azdart" -v nix-store:/nix nixos/nix bash -c "cd /azdart && echo 'experimental-features = nix-command flakes' > /etc/nix/nix.conf && nix flake lock"
```

### Version Bump Checklist

When releasing a new Azdart version, update these files:

| # | File | What to Change |
|---|------|---------------|
| 1 | `cli/azd` line 5 | `AZDART_VERSION="X.Y.Z"` |
| 2 | `iso/iso-config.nix` line 9 | `isoName = "azdart-CODENAME-X.Y.Z.iso"` |
| 3 | `iso/iso-config.nix` lines 20-23 | `VERSION`, `VERSION_ID`, `VERSION_CODENAME`, `PRETTY_NAME` |
| 4 | `iso/iso-config.nix` line 32 | Banner: `Azdart CODENAME vX.Y.Z` |
| 5 | `iso/iso-config.nix` line 89 | Getty help line version |
| 6 | `cli/lib/setup.sh` lines 312-313 | `VERSION`, `PRETTY_NAME` |
| 7 | `cli/default.nix` line 5 | `version = "X.Y.Z"` |

### Why This Matters for Forensics

| Requirement | How Azdart Satisfies It |
|-------------|------------------------|
| Reproducibility | `flake.lock` guarantees identical builds across machines and time |
| Auditability | `flake.lock` is committed to git — every change is tracked |
| Verification | Any party can clone the repo and `nix build .#iso` to get the same system |
| Daubert compliance | The exact software environment is mathematically verifiable |
| Chain of custody | `azd signature` captures the system hash derived from `flake.lock` |

---

## Generating the Bootable ISO

### Option A: On native NixOS

```bash
nix build .#iso
ls -lh ./result/iso/
# azdart-azureus-0.5.0-alpha.iso
```

### Option B: With Docker (from Windows/Mac/Linux)

Docker builds use a `nix-store` volume to cache packages between runs. Without it, every build downloads everything from scratch and hits GitHub rate limits (HTTP 429).

**First time setup — GitHub token (avoids rate-limiting):**

1. Go to **GitHub > Settings > Developer settings > Personal access tokens > Tokens (classic)**
2. Generate a token (no permissions needed for public repos)
3. Pass it inside the container as shown below

**Linux/Mac:**
```bash
docker run -it --rm \
  -v "$(pwd):/azdart" \
  -v nix-store:/nix \
  nixos/nix bash

# Inside the container:
echo 'experimental-features = nix-command flakes' > /etc/nix/nix.conf
echo 'access-tokens = github.com=ghp_YOUR_TOKEN_HERE' >> /etc/nix/nix.conf
cd /azdart
nix build .#iso --print-build-logs
mkdir -p /azdart/build
cp result/iso/*.iso /azdart/build/
exit
```

**Windows (MINGW64/Git Bash):**
```bash
docker run -it --rm \
  -v "D:/your/actual/path/to/azdart:/azdart" \
  -v nix-store:/nix \
  nixos/nix bash

# Inside the container:
echo 'experimental-features = nix-command flakes' > /etc/nix/nix.conf
echo 'access-tokens = github.com=ghp_YOUR_TOKEN_HERE' >> /etc/nix/nix.conf
cd /azdart
nix build .#iso --print-build-logs
mkdir -p /azdart/build
cp result/iso/*.iso /azdart/build/
exit
```

> **Note:** The `-v nix-store:/nix` flag creates a persistent Docker volume.
> First build downloads ~2-4 GB of packages. Subsequent builds are fast because
> packages are cached. To free the cache: `docker volume rm nix-store`.

> **Tip:** If Docker has issues with spaces in the path, copy the project
> to a path without spaces first (e.g. `D:/azdart`).

### Option C: GitHub Actions

Push to the repository. CI generates and validates automatically.

---

## Installing on SSD with LUKS2

There are two installation methods: **automatic** (recommended) and **manual**.

### Requirements

- USB drive of at least 4GB (with the Azdart ISO flashed)
- PC with UEFI
- Target SSD (all contents will be erased)

### Step 1: Flash ISO to USB

**Windows** with Rufus:
1. Open Rufus
2. Select the ISO `azdart-azureus-0.5.0-alpha.iso`
3. Select the USB drive
4. Partition scheme: GPT
5. Click Start

**Linux:**
```bash
sudo dd if=./result/iso/azdart-azureus-0.5.0-alpha.iso of=/dev/sdX bs=4M status=progress
sync
```

### Step 2: Boot from USB

1. Insert USB into the target PC
2. Enter BIOS/UEFI (F2, F12, DEL depending on the PC)
3. Select boot from USB
4. Wait for the Azdart XFCE desktop to load
5. User: `azd` | Password: `azd`

---

### Automatic Installation (recommended)

From the live desktop, open a terminal and run:

```bash
sudo azd setup install
```

The guided installer performs 9 automatic steps:

```
╔═══════════════════════════════════════════════════════╗
║     Azdart — LUKS2 + LVM Encrypted Installation   ║
║     Forensic-grade full disk encryption               ║
╚═══════════════════════════════════════════════════════╝

Step 1/9 — Shows available disks and asks to select the target
Step 2/9 — Partitions the disk (EFI 512MB + LUKS2 container)
Step 3/9 — Creates LUKS2 container with forensic parameters:
             Cipher:      AES-256-XTS
             KDF:         Argon2id
             Hash:        SHA-256
             Sector size: 4096
           → ASKS for the encryption passphrase (REMEMBER IT)
Step 4/9 — Opens the encrypted container
Step 5/9 — Creates LVM volumes inside LUKS2:
             VG: azdart
             ├── LV: system  (40GB)  → /
             ├── LV: swap    (8GB)   → swap
             └── LV: persist (rest)  → /persist
Step 6/9 — Formats (FAT32 boot + ext4 system + ext4 persist + swap)
Step 7/9 — Mounts filesystems at /mnt
Step 8/9 — Generates NixOS configuration with LUKS2 + LVM + Azdart branding
           → Shows the configuration for review before continuing
Step 9/9 — Runs nixos-install
           → ASKS for the root password of the installed system
```

When finished, the installer asks if you want to reboot.

**After reboot:**
1. Remove the USB drive
2. The PC boots and asks for the LUKS2 passphrase (from step 3)
3. LVM volumes activate automatically after decryption
4. The XFCE login screen appears
5. Login: `azd` / `azd`
6. **Change the password immediately:** `passwd`
7. Verify the system: `azd status`

---

### Manual Installation (advanced)

For those who prefer full control over partitioning. Uses LVM over LUKS2.

#### Step 3: Identify the SSD

```bash
lsblk
```

Find the target SSD (example: `/dev/nvme0n1` or `/dev/sda`).
**WARNING:** Do not select the USB you booted from.

#### Step 4: Partition the SSD

Only 2 partitions needed — swap goes inside LVM.

```bash
sudo parted /dev/nvme0n1 -- mklabel gpt
sudo parted /dev/nvme0n1 -- mkpart ESP fat32 1MiB 512MiB
sudo parted /dev/nvme0n1 -- set 1 esp on
sudo parted /dev/nvme0n1 -- mkpart primary 512MiB 100%
```

#### Step 5: Encrypt with LUKS2

```bash
# Encrypt — ASKS FOR PASSPHRASE, REMEMBER IT
sudo cryptsetup luksFormat --type luks2 \
  --cipher aes-xts-plain64 \
  --key-size 512 \
  --hash sha256 \
  --pbkdf argon2id \
  --sector-size 4096 \
  --label AZDART_LUKS \
  /dev/nvme0n1p2

sudo cryptsetup open /dev/nvme0n1p2 azd-crypt
```

#### Step 6: Create LVM volumes

```bash
sudo pvcreate /dev/mapper/azd-crypt
sudo vgcreate azdart /dev/mapper/azd-crypt

sudo lvcreate -L 40G -n system azdart
sudo lvcreate -L 8G  -n swap   azdart
sudo lvcreate -l 100%FREE -n persist azdart
```

Verify:
```bash
sudo lvs azdart
```

#### Step 7: Format

```bash
sudo mkfs.fat -F 32 -n AZDART_BOOT /dev/nvme0n1p1
sudo mkfs.ext4 -L AZDART_SYSTEM /dev/azdart/system
sudo mkfs.ext4 -L AZDART_PERSIST /dev/azdart/persist
sudo mkswap -L AZDART_SWAP /dev/azdart/swap
```

#### Step 8: Mount

```bash
sudo mount /dev/azdart/system /mnt
sudo mkdir -p /mnt/boot /mnt/persist
sudo mount /dev/nvme0n1p1 /mnt/boot
sudo mount /dev/azdart/persist /mnt/persist
sudo swapon /dev/azdart/swap
```

#### Step 9: Generate configuration

```bash
sudo nixos-generate-config --root /mnt
```

#### Step 10: Configure LUKS + LVM in NixOS

Verify that `/mnt/etc/nixos/hardware-configuration.nix` includes the LUKS device and LVM volumes. Also ensure the LUKS device has `preLVM = true`:

```nix
boot.initrd.luks.devices."azd-crypt" = {
  device = "/dev/disk/by-uuid/YOUR-PARTITION-UUID";
  preLVM = true;  # Open LUKS before activating LVM
};
```

Get the UUID: `sudo blkid /dev/nvme0n1p2`

#### Step 11: Install

```bash
sudo nixos-install --flake github:quaixar-tech/azdart#azdart
```

#### Step 12: Reboot

```bash
sudo reboot
```

Remove the USB. On boot:
1. systemd-boot shows the Azdart menu
2. Asks for the LUKS2 decryption passphrase
3. LVM volumes activate automatically
4. Boots the XFCE desktop
5. Login with user `azd`, password `azd` (change with `passwd`)

---

## Post-Installation Setup

After installing and rebooting, these are the recommended steps in order.

### 1. Change user password

```bash
passwd
```

### 2. Configure VPN (WireGuard)

The VPN is the primary network traffic protection. Azdart comes with WireGuard installed and ready — you only need the configuration from your VPN provider.

#### Option A: Commercial VPN provider (Mullvad, ProtonVPN, IVPN)

Most VPN providers offer downloadable WireGuard configuration files:

1. Download the `.conf` file from your VPN provider's panel
2. Copy it to the system:

```bash
# From a USB with the configuration file
sudo cp /mnt/usb/wg-vpn.conf /etc/wireguard/azd-vpn.conf

# Or create it manually with the provider's data
sudo nano /etc/wireguard/azd-vpn.conf
```

3. Typical content (data provided by your VPN provider):

```ini
[Interface]
PrivateKey = YOUR_PRIVATE_KEY_HERE
Address = 10.66.66.2/32
DNS = 10.64.0.1

[Peer]
PublicKey = SERVER_PUBLIC_KEY
Endpoint = vpn-server.example.com:51820
AllowedIPs = 0.0.0.0/0, ::/0
PersistentKeepalive = 25
```

4. Connect:

```bash
sudo wg-quick up azd-vpn
```

5. Verify it works:

```bash
# Check connection status
sudo wg show

# Verify public IP (should be the VPN's, not yours)
curl ifconfig.me
```

#### Option B: Self-hosted VPN server

If you have your own VPN server:

**On the server:**
```bash
# Generate keys
wg genkey | tee server-private.key | wg pubkey > server-public.key
wg genkey | tee client-private.key | wg pubkey > client-public.key
```

**On Azdart** (`/etc/wireguard/azd-vpn.conf`):
```ini
[Interface]
PrivateKey = CONTENTS_OF_client-private.key
Address = 10.0.0.2/24
DNS = 1.1.1.1

[Peer]
PublicKey = CONTENTS_OF_server-public.key
Endpoint = YOUR_SERVER_IP:51820
AllowedIPs = 0.0.0.0/0
PersistentKeepalive = 25
```

#### Option C: OpenVPN (corporate)

If your organization uses OpenVPN:

```bash
sudo openvpn --config /path/to/file.ovpn
```

### 3. Activate Kill Switch

Once the VPN is connected, activate the kill switch so that if the VPN drops, all traffic is cut:

```bash
azd killswitch on
```

Verify:
```bash
azd killswitch status
```

**Result:** If the VPN disconnects, all traffic is automatically blocked. No data leaves unencrypted.

To deactivate (requires confirmation):
```bash
azd killswitch off
```

### 4. Configure GPG (for signing evidence)

```bash
azd setup gpg
```

This generates a GPG key for signing evidence artifacts. Use your real name and professional email.

### 5. Update antivirus definitions

```bash
sudo freshclam
```

### 6. Verify the system

```bash
azd status
```

### Post-installation summary

```
┌─────────────────────────────────────────────────────────┐
│  POST-INSTALLATION — Recommended order                   │
│                                                         │
│  1. passwd                      ← Change password        │
│  2. sudo nano /etc/wireguard/   ← Configure VPN          │
│     azd-vpn.conf                                       │
│  3. sudo wg-quick up azd-vpn   ← Connect VPN            │
│  4. azd killswitch on          ← Activate kill switch    │
│  5. azd setup gpg              ← Configure GPG           │
│  6. sudo freshclam              ← Update antivirus        │
│  7. azd status                 ← Verify everything       │
│                                                         │
│  Estimated time: 5-10 minutes                           │
└─────────────────────────────────────────────────────────┘
```

---

## Updating NixOS Without Losing Data

Thanks to the LVM layout, the OS (`system` LV) is completely separate from your data (`persist` LV). You can update or reinstall NixOS without losing cases, GPG keys, configs, or audit logs.

### Method 1: Normal NixOS Update (recommended)

For routine updates (new packages, security patches), just rebuild:

```bash
# From the running Azdart system
cd /etc/nixos
sudo nixos-rebuild switch --flake github:quaixar-tech/azdart#azdart

# Or if using local configuration
sudo nixos-rebuild switch
```

This is non-destructive — it builds a new generation in the Nix store and adds it to the boot menu. You can always roll back:

```bash
# Roll back to previous generation
sudo nixos-rebuild switch --rollback

# Or select a previous generation from the systemd-boot menu at boot
```

### Method 2: Clean Reinstall (preserving /persist)

When you want a fresh OS install (e.g., major version upgrade, corrupted system, or starting clean):

```bash
# 1. Boot from the Azdart USB (live ISO)

# 2. Open the encrypted disk
sudo cryptsetup open /dev/disk/by-label/AZDART_LUKS azd-crypt

# 3. Activate LVM
sudo vgchange -ay azdart

# 4. Format ONLY the system volume (NOT persist!)
sudo mkfs.ext4 -L AZDART_SYSTEM /dev/azdart/system

# 5. Mount everything
sudo mount /dev/azdart/system /mnt
sudo mkdir -p /mnt/boot /mnt/persist
sudo mount /dev/disk/by-label/AZDART_BOOT /mnt/boot
sudo mount /dev/azdart/persist /mnt/persist
sudo swapon /dev/azdart/swap

# 6. Generate fresh NixOS config
sudo nixos-generate-config --root /mnt

# 7. Install the new version
sudo nixos-install --flake github:quaixar-tech/azdart#azdart

# 8. Reboot
sudo reboot
```

**What is preserved in `/persist`:**

| Directory | Content |
|-----------|---------|
| `/persist/etc/nixos` | Your NixOS configuration |
| `/persist/var/log` | Audit logs, system logs |
| `/persist/home/azd/.gnupg` | GPG keys for evidence signing |
| `/persist/home/azd/.ssh` | SSH keys |
| `/persist/home/azd/.config` | User configuration |
| `/persist/home/azd/cases` | Forensic cases and evidence |

**What is wiped (system LV only):**

| Directory | Content |
|-----------|---------|
| `/nix/store` | All packages (rebuilt during install) |
| `/etc` | System config (regenerated) |
| `/usr`, `/bin` | System binaries (managed by Nix) |

### Method 3: Resize Volumes

If you need more space for data or the OS:

```bash
# Example: Shrink system from 40GB to 30GB, grow persist by 10GB

# 1. Boot from USB, open LUKS, activate LVM (steps 1-3 above)

# 2. Check current sizes
sudo lvs azdart

# 3. Shrink the filesystem first, then the LV
sudo e2fsck -f /dev/azdart/system
sudo resize2fs /dev/azdart/system 30G
sudo lvreduce -L 30G /dev/azdart/system

# 4. Grow the persist LV and filesystem
sudo lvextend -l +100%FREE /dev/azdart/persist
sudo resize2fs /dev/azdart/persist
```

---

## Users & Access

### Live ISO

| User | Password | Sudo | Description |
|------|----------|------|-------------|
| `azd` | `azd` | Yes (with password) | Live ISO user |

### System installed on SSD

| User | Password | Sudo | Description |
|------|----------|------|-------------|
| `azd` | `azd` (change with `passwd`) | Yes (with password) | Forensic analyst |
| `root` | Set during `nixos-install` | N/A | Administrator |

### Encryption

| What | Password | When prompted |
|------|----------|---------------|
| LUKS2 (disk) | Set in step 5 | On PC power-on, before login (before LVM) |
| Root | Set in `nixos-install` | Only with `su -` |
| Forensic | Initial `azd` | At login or `sudo` |

---

## Audit Trail

All critical actions are recorded immutably:

### What is recorded

| Action | What the log contains |
|--------|----------------------|
| Mode change (forensic/repair) | Date, user, previous mode, new mode, reason |
| Disk mount | Date, user, device, mount point, mode (RO/RW) |
| Device hash | Date, device, SHA-256 of first sector |
| Cancelled attempt | Date, user, attempted mode, reason |

### Where it is stored

| File | Protection |
|------|------------|
| `/var/log/azd/audit.log` | `chattr +a` (append-only, cannot be deleted or modified) |
| `journald` (syslog) | System backup |
| auditd (`/var/log/audit/`) | Kernel audit rules |

### Querying the audit trail

```bash
azd mode log                           # Mode change and mount log
sudo journalctl -t azd-mode            # journald log (mode)
sudo journalctl -t azd-mount           # journald log (mount)
sudo ausearch -k evidence_access        # auditd: evidence access
```

---

## Complete Workflow Example

Scenario: "I want to add `hashcat`, rebuild the ISO, install on SSD with LUKS2, analyze a Windows disk, and then clean it."

```bash
# === DEVELOPMENT (on Windows/WSL) ===

# 1. Add hashcat to nixos/tools/utilities/default.nix
# 2. Validate
git add -A
nix flake check

# 3. Generate ISO with Docker (see "Option B" for full setup)
docker run -it --rm --dns 8.8.8.8 -v "/path/to/azdart:/azdart" -v nix-store:/nix nixos/nix bash 
echo 'experimental-features = nix-command flakes' > /etc/nix/nix.conf
echo 'access-tokens = github.com=ghp_YOUR_TOKEN' >> /etc/nix/nix.conf

cd /azdart
nix build .#iso --print-build-logs
mkdir -p /azdart/build
cp result/iso/*.iso /azdart/build/
exit

# 4. Flash to USB with Rufus

# === INSTALLATION (on target PC) ===

# 5. Boot USB > Partition SSD > LUKS2 > nixos-install
#    (see "Installing on SSD with LUKS2" section)

# === FORENSIC USE ===

# 6. Boot from SSD, enter LUKS2 passphrase
# 7. Login: azd / azd

# 8. Analyze Windows disk (forensic mode, read-only)
azd mode status                    # Verify: FORENSIC
azd mount /dev/sdb1 /mnt/windows   # Mounts read-only
# ... analyze with sleuthkit, yara, etc ...

# 9. Switch to repair mode for cleanup
azd mode repair
# > Reason: "Trojan malware cleanup case 2025-001"
# > Confirm: yes
azd mount /dev/sdb1 /mnt/windows   # Now mounts read/write
# ... clean malware, repair files ...

# 10. Return to forensic mode
azd mode forensic

# 11. Verify audit trail
azd mode log
```

---

## Quick Reference

| Action                        | Command                                          |
|-------------------------------|--------------------------------------------------|
| Build CLI                     | `nix build .#azd-cli`                           |
| Validate modules              | `nix flake check`                                |
| Generate ISO                  | `nix build .#iso`                                |
| Search package in nixpkgs     | `nix search nixpkgs#name`                        |
| Evaluate option               | `nix eval .#nixosConfigurations.azdart.config.azd.enable` |
| Update dependencies           | `nix flake update`                               |
| Clean old builds              | `nix-collect-garbage -d`                         |
| View dependency tree          | `nix flake metadata`                             |
| CLI tests                     | `bash tests/cli-tests/run-tests.sh`              |
| View current mode             | `azd mode status`                               |
| Switch to forensic            | `azd mode forensic`                             |
| Switch to repair              | `azd mode repair`                               |
| View audit log                | `azd mode log`                                  |
| List disks                    | `azd mount --list`                              |
| Mount disk                    | `azd mount /dev/sdX /mnt/point`                 |
| Force read/write mount        | `azd mount --rw /dev/sdX`                       |
| Activate kill switch          | `azd killswitch on`                             |
| Kill switch status            | `azd killswitch status`                         |
| Deactivate kill switch        | `azd killswitch off`                            |
| Install on SSD                | `sudo azd setup install`                        |
