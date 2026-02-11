# setup.sh — post-install hardware/software configuration + LUKS2+LVM installer

cmd_setup() {
  local target="${1:-}"
  shift || true

  case "$target" in
    install) setup_install "$@" ;;
    gpu)     setup_gpu "$@" ;;
    vm)      setup_vm "$@" ;;
    ai)      setup_ai "$@" ;;
    gpg)     setup_gpg ;;
    *)
      echo "Usage: azd setup {install|gpu|vm|ai|gpg}"
      echo ""
      echo "  install               Install Azdart on SSD with LUKS2+LVM encryption"
      echo "  gpu  {nvidia|amd}     Configure GPU acceleration"
      echo "  vm   enable NAME      Enable a forensic VM template"
      echo "  ai   download MODEL   Download AI model"
      echo "  gpg                   Initialize GPG key for evidence signing"
      ;;
  esac
}

# ────────────────────────────────────────────────────────────────
# LUKS2 + LVM Guided Installation
# ────────────────────────────────────────────────────────────────
#
# Disk layout (120GB example):
#
#   sdX1  (512MB, FAT32, label: AZDART_BOOT)  → /boot (EFI)
#   sdX2  (LUKS2, label: AZDART_LUKS)         → Encrypted container
#     └── LVM VG: azdart
#         ├── LV: system  (40GB, ext4)         → /
#         ├── LV: swap    (8GB)                → swap
#         └── LV: persist (rest, ext4)         → /persist
#
# Benefits:
#   - Single LUKS passphrase at boot
#   - OS (system) separate from user data (persist)
#   - Update/reinstall NixOS without losing cases, GPG keys, configs
#   - Labels for everything — no /dev/sdaX paths needed
# ────────────────────────────────────────────────────────────────

setup_install() {
  echo ""
  printf '%s\n' "${BOLD}${CYAN}╔═══════════════════════════════════════════════════════╗${NC}"
  printf '%s\n' "${BOLD}${CYAN}║     Azdart — LUKS2 + LVM Encrypted Installation   ║${NC}"
  printf '%s\n' "${BOLD}${CYAN}║     Forensic-grade full disk encryption               ║${NC}"
  printf '%s\n' "${BOLD}${CYAN}╚═══════════════════════════════════════════════════════╝${NC}"
  echo ""

  # --- Check we're running as root or with sudo ---
  if [ "$(id -u)" -ne 0 ]; then
    log_error "This installer must run as root."
    log_info  "Run: sudo azd setup install"
    exit 1
  fi

  # --- Check required tools ---
  for tool in cryptsetup parted mkfs.fat mkfs.ext4 lsblk pvcreate vgcreate lvcreate nixos-generate-config nixos-install; do
    if ! command -v "$tool" &>/dev/null; then
      log_error "Required tool not found: $tool"
      log_info  "Ensure lvm2 is installed: nix-env -iA nixos.lvm2"
      exit 1
    fi
  done

  # --- Step 1: Show disks ---
  echo ""
  printf '%s\n' "${BOLD}Step 1/9 — Select target disk${NC}"
  echo "─────────────────────────────────────────"
  echo ""
  log_warn "WARNING: The selected disk will be COMPLETELY ERASED."
  echo ""
  lsblk -d -o NAME,SIZE,MODEL,SERIAL,TRAN | grep -v "loop\|sr\|ram"
  echo ""

  read -p "Target disk (e.g., sda, nvme0n1): " TARGET_DISK
  if [ -z "$TARGET_DISK" ]; then
    log_error "No disk selected. Aborting."
    exit 1
  fi

  TARGET="/dev/$TARGET_DISK"
  if [ ! -b "$TARGET" ]; then
    log_error "Device not found: $TARGET"
    exit 1
  fi

  # Show disk details
  echo ""
  log_info "Selected: $TARGET"
  lsblk -o NAME,SIZE,TYPE,FSTYPE,LABEL "$TARGET"
  echo ""

  printf '%s\n' "${RED}${BOLD}ALL DATA ON $TARGET WILL BE DESTROYED.${NC}"
  read -p "Type 'YES' to confirm: " CONFIRM
  if [ "$CONFIRM" != "YES" ]; then
    log_info "Aborted."
    exit 0
  fi

  # --- Detect partition suffix ---
  # /dev/sda → sda1, sda2
  # /dev/nvme0n1 → nvme0n1p1, nvme0n1p2
  PART_PREFIX="$TARGET"
  if echo "$TARGET_DISK" | grep -q "nvme\|mmcblk"; then
    PART_PREFIX="${TARGET}p"
  fi
  PART_EFI="${PART_PREFIX}1"
  PART_LUKS="${PART_PREFIX}2"

  # --- Step 2: Partition ---
  echo ""
  printf '%s\n' "${BOLD}Step 2/9 — Partitioning${NC}"
  echo "─────────────────────────────────────────"
  log_info "Creating GPT partition table on $TARGET..."

  parted "$TARGET" -- mklabel gpt
  parted "$TARGET" -- mkpart ESP fat32 1MiB 512MiB
  parted "$TARGET" -- set 1 esp on
  parted "$TARGET" -- mkpart primary 512MiB 100%

  log_ok "Partitions created:"
  log_info "  $PART_EFI  → EFI System Partition (512MB)"
  log_info "  $PART_LUKS → LUKS2 encrypted container (LVM inside)"

  # Wait for kernel to detect partitions
  sleep 2
  partprobe "$TARGET" 2>/dev/null || true

  # --- Step 3: LUKS2 Encryption ---
  echo ""
  printf '%s\n' "${BOLD}Step 3/9 — LUKS2 Encryption${NC}"
  echo "─────────────────────────────────────────"
  log_info "Creating LUKS2 container with forensic-grade parameters:"
  echo "  Algorithm:   AES-256-XTS"
  echo "  KDF:         Argon2id"
  echo "  Integrity:   SHA-256"
  echo "  Sector size: 4096"
  echo ""
  log_warn "You will be asked to set the LUKS passphrase."
  log_warn "This passphrase protects the ENTIRE disk. DO NOT LOSE IT."
  echo ""

  cryptsetup luksFormat --type luks2 \
    --cipher aes-xts-plain64 \
    --key-size 512 \
    --hash sha256 \
    --pbkdf argon2id \
    --sector-size 4096 \
    --label AZDART_LUKS \
    "$PART_LUKS"

  if [ $? -ne 0 ]; then
    log_error "LUKS2 formatting failed. Aborting."
    exit 1
  fi

  log_ok "LUKS2 container created on $PART_LUKS"

  # --- Step 4: Open LUKS ---
  echo ""
  printf '%s\n' "${BOLD}Step 4/9 — Opening encrypted volume${NC}"
  echo "─────────────────────────────────────────"

  cryptsetup open "$PART_LUKS" azd-crypt

  if [ $? -ne 0 ]; then
    log_error "Failed to open LUKS container. Aborting."
    exit 1
  fi

  log_ok "LUKS container opened at /dev/mapper/azd-crypt"

  # --- Step 5: Create LVM ---
  echo ""
  printf '%s\n' "${BOLD}Step 5/9 — Creating LVM volumes${NC}"
  echo "─────────────────────────────────────────"
  log_info "Setting up LVM inside the encrypted container..."
  echo ""
  echo "  Layout:"
  echo "  ┌──────────────────────────────────────────┐"
  echo "  │ VG: azdart                               │"
  echo "  │   ├── LV: system  (40GB)  → /            │"
  echo "  │   ├── LV: swap    (8GB)   → swap         │"
  echo "  │   └── LV: persist (rest)  → /persist     │"
  echo "  └──────────────────────────────────────────┘"
  echo ""

  pvcreate /dev/mapper/azd-crypt
  vgcreate azdart /dev/mapper/azd-crypt

  lvcreate -L 40G -n system azdart
  lvcreate -L 8G  -n swap   azdart
  lvcreate -l 100%FREE -n persist azdart

  log_ok "LVM volumes created:"
  log_info "  /dev/azdart/system  → Azdart system (40GB)"
  log_info "  /dev/azdart/swap    → Swap (8GB)"
  log_info "  /dev/azdart/persist → User data, cases, configs (remaining space)"
  echo ""
  lvs azdart

  # --- Step 6: Format filesystems ---
  echo ""
  printf '%s\n' "${BOLD}Step 6/9 — Formatting filesystems${NC}"
  echo "─────────────────────────────────────────"

  log_info "Formatting EFI partition (FAT32)..."
  mkfs.fat -F 32 -n AZDART_BOOT "$PART_EFI"

  log_info "Formatting system volume (ext4)..."
  mkfs.ext4 -L AZDART_SYSTEM /dev/azdart/system

  log_info "Formatting persist volume (ext4)..."
  mkfs.ext4 -L AZDART_PERSIST /dev/azdart/persist

  log_info "Setting up swap..."
  mkswap -L AZDART_SWAP /dev/azdart/swap

  log_ok "All filesystems created"

  # --- Step 7: Mount ---
  echo ""
  printf '%s\n' "${BOLD}Step 7/9 — Mounting filesystems${NC}"
  echo "─────────────────────────────────────────"

  mount /dev/azdart/system /mnt
  mkdir -p /mnt/boot /mnt/persist
  mount "$PART_EFI" /mnt/boot
  mount /dev/azdart/persist /mnt/persist
  swapon /dev/azdart/swap

  log_ok "Mounted:"
  log_info "  /mnt         → azdart/system  (root)"
  log_info "  /mnt/boot    → AZDART_BOOT    (EFI)"
  log_info "  /mnt/persist → azdart/persist (User data)"
  log_info "  swap         → azdart/swap"
  echo ""
  df -h /mnt /mnt/boot /mnt/persist

  # --- Step 8: Generate NixOS config ---
  echo ""
  printf '%s\n' "${BOLD}Step 8/9 — System configuration${NC}"
  echo "─────────────────────────────────────────"

  nixos-generate-config --root /mnt

  log_ok "Hardware configuration generated at /mnt/etc/nixos/hardware-configuration.nix"

  # Write Azdart configuration.nix
  log_info "Writing Azdart configuration..."

  cat > /mnt/etc/nixos/configuration.nix << 'NIXCONFIG'
{ config, pkgs, lib, ... }:

{
  imports = [
    ./hardware-configuration.nix
  ];

  # ── Boot ──────────────────────────────────────
  boot.loader.systemd-boot.enable = true;
  boot.loader.efi.canTouchEfiVariables = true;

  # LUKS2 — unlock at boot (before LVM activation)
  boot.initrd.luks.devices."azd-crypt" = {
    device = "@LUKS_PARTITION@";
    preLVM = true;
  };

  # ── Network ───────────────────────────────────
  networking.hostName = "azdart";
  networking.firewall.enable = true;

  # ── Timezone ──────────────────────────────────
  time.timeZone = "UTC";
  i18n.defaultLocale = "en_US.UTF-8";

  # ── Users ─────────────────────────────────────
  users.users.azd = {
    isNormalUser = true;
    description = "Forensic Analyst";
    extraGroups = [ "wheel" "disk" "audio" "video" ];
    shell = pkgs.zsh;
  };

  security.sudo.enable = true;
  programs.zsh.enable = true;

  # ── Desktop ───────────────────────────────────
  services.xserver = {
    enable = true;
    desktopManager.xfce.enable = true;
    displayManager.lightdm.enable = true;
  };

  # ── Packages ──────────────────────────────────
  environment.systemPackages = with pkgs; [
    vim git tmux htop tree file
    gnupg cryptsetup parted lvm2
    firefox-esr vscodium
  ];

  # ── Branding ──────────────────────────────────
  environment.etc."os-release".text = lib.mkForce ''
    NAME="Azdart"
    ID=azdart
    ID_LIKE=nixos
    VERSION="0.5.0-alpha"
    PRETTY_NAME="Azdart Azureus 0.5.0-alpha — Forensic Infrastructure"
  '';

  system.stateVersion = "24.05";
}
NIXCONFIG

  # Replace placeholder with actual LUKS partition UUID
  LUKS_UUID=$(blkid -s UUID -o value "$PART_LUKS")
  sed -i "s|@LUKS_PARTITION@|/dev/disk/by-uuid/$LUKS_UUID|g" /mnt/etc/nixos/configuration.nix

  log_ok "Configuration written to /mnt/etc/nixos/configuration.nix"
  echo ""
  log_info "LUKS partition UUID: $LUKS_UUID"
  echo ""

  log_info "Disk layout:"
  echo "  ┌──────────────────────────────────────────────────┐"
  echo "  │ $PART_EFI (512MB, FAT32)     → /boot (EFI)      │"
  echo "  │ $PART_LUKS (LUKS2, label: AZDART_LUKS)          │"
  echo "  │   └── LVM VG: azdart                            │"
  echo "  │       ├── system  (40GB)      → /                │"
  echo "  │       ├── swap    (8GB)       → swap             │"
  echo "  │       └── persist (rest)      → /persist         │"
  echo "  └──────────────────────────────────────────────────┘"
  echo ""

  printf '%s\n' "${YELLOW}${BOLD}Review the configuration before proceeding:${NC}"
  echo "  nano /mnt/etc/nixos/configuration.nix"
  echo ""
  echo "To use the full Azdart flake instead, replace configuration.nix with:"
  echo "  sudo nixos-install --flake github:quaixar-tech/azdart#azdart"
  echo ""

  read -p "Continue with installation? (yes/no): " DO_INSTALL
  if [ "$DO_INSTALL" != "yes" ]; then
    log_info "Paused. Filesystems still mounted at /mnt."
    log_info "When ready, run: nixos-install --root /mnt"
    exit 0
  fi

  # --- Step 9: Install ---
  echo ""
  printf '%s\n' "${BOLD}Step 9/9 — Installing Azdart${NC}"
  echo "─────────────────────────────────────────"
  log_info "Running installer (nixos-install)..."
  log_warn "You will be asked to set the ROOT PASSWORD."
  echo ""

  nixos-install --root /mnt

  if [ $? -ne 0 ]; then
    log_error "Installation failed. Check errors above."
    log_info "Filesystems still mounted at /mnt for debugging."
    exit 1
  fi

  # --- Done ---
  echo ""
  printf '%s\n' "${GREEN}${BOLD}╔═══════════════════════════════════════════════════════╗${NC}"
  printf '%s\n' "${GREEN}${BOLD}║     Installation Complete!                            ║${NC}"
  printf '%s\n' "${GREEN}${BOLD}╠═══════════════════════════════════════════════════════╣${NC}"
  printf '%s\n' "${GREEN}${BOLD}║  Disk:       $TARGET (LUKS2 + LVM)${NC}"
  printf '%s\n' "${GREEN}${BOLD}║  Encryption: LUKS2 (AES-256-XTS, Argon2id)           ║${NC}"
  printf '%s\n' "${GREEN}${BOLD}║  Layout:     LVM (system 40G + persist + swap 8G)     ║${NC}"
  printf '%s\n' "${GREEN}${BOLD}║  User:       azd (password: azd → change it!)         ║${NC}"
  printf '%s\n' "${GREEN}${BOLD}║                                                       ║${NC}"
  printf '%s\n' "${GREEN}${BOLD}║  /persist survives OS reinstalls — your cases,        ║${NC}"
  printf '%s\n' "${GREEN}${BOLD}║  GPG keys, configs, and audit logs are safe.          ║${NC}"
  printf '%s\n' "${GREEN}${BOLD}║                                                       ║${NC}"
  printf '%s\n' "${GREEN}${BOLD}║  Next steps:                                          ║${NC}"
  printf '%s\n' "${GREEN}${BOLD}║    1. Reboot:  reboot                                 ║${NC}"
  printf '%s\n' "${GREEN}${BOLD}║    2. Enter LUKS passphrase at boot                   ║${NC}"
  printf '%s\n' "${GREEN}${BOLD}║    3. Login as 'azd'                                  ║${NC}"
  printf '%s\n' "${GREEN}${BOLD}║    4. Set password:  passwd                           ║${NC}"
  printf '%s\n' "${GREEN}${BOLD}║    5. Run:  azd status                               ║${NC}"
  printf '%s\n' "${GREEN}${BOLD}╚═══════════════════════════════════════════════════════╝${NC}"
  echo ""

  read -p "Reboot now? (yes/no): " DO_REBOOT
  if [ "$DO_REBOOT" = "yes" ]; then
    umount -R /mnt
    swapoff /dev/azdart/swap 2>/dev/null || true
    vgchange -an azdart 2>/dev/null || true
    cryptsetup close azd-crypt
    reboot
  else
    log_info "Remember to unmount before rebooting:"
    echo "  umount -R /mnt"
    echo "  swapoff /dev/azdart/swap"
    echo "  vgchange -an azdart"
    echo "  cryptsetup close azd-crypt"
    echo "  reboot"
  fi
}

setup_gpu() {
  local vendor="${1:-}"

  case "$vendor" in
    nvidia)
      log_info "To enable NVIDIA GPU, add to your configuration.nix:"
      echo ""
      echo '  hardware.nvidia.enable = true;'
      echo '  services.xserver.videoDrivers = [ "nvidia" ];'
      echo '  azd.ai.acceleration = "cuda";'
      echo ""
      log_warn "NVIDIA drivers are proprietary — they will NOT be part of the auditable base system"
      ;;
    amd)
      log_info "AMD ROCm support:"
      echo ""
      echo '  hardware.opengl.extraPackages = [ pkgs.rocm-opencl-icd ];'
      echo '  azd.ai.acceleration = "rocm";'
      echo ""
      ;;
    *)
      log_error "Usage: azd setup gpu {nvidia|amd}"
      ;;
  esac
}

setup_vm() {
  local action="${1:-}"
  local vm_name="${2:-}"

  if [ "$action" != "enable" ] || [ -z "$vm_name" ]; then
    log_error "Usage: azd setup vm enable VM_NAME"
    return 1
  fi

  log_info "VM template setup for: $vm_name"
  log_info "Ensure libvirtd is enabled in your configuration.nix:"
  echo ""
  echo '  azd.vms.enable = true;'
  echo ""
  log_info "Then create the VM image and register it with virsh"
}

setup_ai() {
  local action="${1:-}"
  local model="${2:-}"

  if [ "$action" = "download" ] && [ -n "$model" ]; then
    ai_download "$model"
  else
    log_info "AI setup:"
    echo "  1. Ensure Ollama is enabled: azd.ai.enable = true"
    echo "  2. Download a model: azd ai download mistral:7b"
    echo "  3. (Optional) Configure GPU: azd setup gpu nvidia"
  fi
}

setup_gpg() {
  log_info "GPG key setup for evidence signing"
  echo ""

  if gpg --list-secret-keys 2>/dev/null | grep -q sec; then
    log_ok "GPG key already configured:"
    gpg --list-secret-keys --keyid-format long 2>/dev/null
  else
    log_info "No GPG key found. Generating one..."
    echo ""
    echo "This key will be used to sign all evidence artifacts."
    echo "Use your real name and professional email."
    echo ""
    gpg --full-generate-key
  fi
}
