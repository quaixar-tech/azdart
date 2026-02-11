{ config, lib, pkgs, ... }:

with lib;

let
  cfg = config.azd;

  # Script to mount external disks with mode awareness
  azd-mount = pkgs.writeShellScriptBin "azd-mount" ''
    set -euo pipefail

    RED=$'\033[0;31m'
    GREEN=$'\033[0;32m'
    YELLOW=$'\033[1;33m'
    CYAN=$'\033[0;36m'
    BOLD=$'\033[1m'
    NC=$'\033[0m'

    MODE_FILE="/var/lib/azd/operation-mode"
    AUDIT_LOG="/var/log/azd/audit.log"
    CURRENT_MODE="forensic"
    if [ -f "$MODE_FILE" ]; then
      CURRENT_MODE=$(cat "$MODE_FILE")
    fi

    usage() {
      printf '%s\n' "''${BOLD}azd-mount''${NC} — Mount disks with forensic safety"
      echo ""
      printf '%s\n' "''${BOLD}USAGE:''${NC}"
      echo "  azd-mount <device> [mountpoint]"
      echo "  azd-mount --rw <device> [mountpoint]   # Force read-write"
      echo "  azd-mount --list                        # List available disks"
      echo ""
      printf '%s\n' "''${BOLD}CURRENT MODE:''${NC} $CURRENT_MODE"
      echo ""
      echo "In FORENSIC mode: disks mount read-only (default)"
      echo "In REPAIR mode:   disks mount read-write"
    }

    audit_log() {
      local action="$1"
      local details="$2"
      local timestamp
      timestamp=$(date -u +%Y-%m-%dT%H:%M:%SZ)
      local user
      user=$(whoami)
      local entry="[$timestamp] USER=$user ACTION=$action MODE=$CURRENT_MODE $details"

      sudo mkdir -p /var/log/azd
      echo "$entry" | sudo tee -a "$AUDIT_LOG" > /dev/null
      logger -t azd-mount "$entry"
    }

    if [ "''${1:-}" = "--list" ] || [ "''${1:-}" = "-l" ]; then
      echo ""
      printf '%s\n' "''${BOLD}Available disks:''${NC}"
      lsblk -o NAME,SIZE,TYPE,FSTYPE,LABEL,MOUNTPOINT
      exit 0
    fi

    if [ "''${1:-}" = "--help" ] || [ "''${1:-}" = "-h" ] || [ -z "''${1:-}" ]; then
      usage
      exit 0
    fi

    FORCE_RW=false
    if [ "''${1:-}" = "--rw" ]; then
      FORCE_RW=true
      shift
    fi

    DEVICE="''${1:?Device required. Example: /dev/sda1}"
    MOUNTPOINT="''${2:-/mnt/evidence}"

    if [ ! -b "$DEVICE" ]; then
      printf '%s\n' "''${RED}[azd-mount]''${NC} Device not found: $DEVICE"
      exit 1
    fi

    sudo mkdir -p "$MOUNTPOINT"

    # Determine mount options based on mode
    if [ "$FORCE_RW" = true ] || [ "$CURRENT_MODE" = "repair" ]; then
      printf '%s\n' "''${YELLOW}[azd-mount]''${NC} WARNING: Mounting ''${BOLD}READ-WRITE''${NC} — $DEVICE -> $MOUNTPOINT"
      printf '%s\n' "''${YELLOW}[azd-mount]''${NC} Changes WILL modify the disk."
      sudo mount -o rw "$DEVICE" "$MOUNTPOINT"
      audit_log "MOUNT_RW" "DEVICE=$DEVICE MOUNTPOINT=$MOUNTPOINT"
    else
      printf '%s\n' "''${GREEN}[azd-mount]''${NC} Mounting ''${BOLD}READ-ONLY''${NC} (forensic) — $DEVICE -> $MOUNTPOINT"
      printf '%s\n' "''${GREEN}[azd-mount]''${NC} Evidence integrity preserved."
      sudo mount -o ro,noatime,noexec "$DEVICE" "$MOUNTPOINT"
      audit_log "MOUNT_RO" "DEVICE=$DEVICE MOUNTPOINT=$MOUNTPOINT"
    fi

    # Hash the device after mounting for integrity baseline
    printf '%s\n' "''${CYAN}[azd-mount]''${NC} Computing SHA-256 of partition table..."
    HASH=$(sudo dd if="$DEVICE" bs=512 count=1 2>/dev/null | sha256sum | cut -d' ' -f1)
    audit_log "DEVICE_HASH" "DEVICE=$DEVICE SHA256=$HASH"
    printf '%s\n' "''${CYAN}[azd-mount]''${NC} Device hash: $HASH"

    echo ""
    df -h "$MOUNTPOINT"
  '';

  # Script to switch operation mode with mandatory audit trail
  azd-mode = pkgs.writeShellScriptBin "azd-mode" ''
    set -euo pipefail

    RED=$'\033[0;31m'
    GREEN=$'\033[0;32m'
    YELLOW=$'\033[1;33m'
    BOLD=$'\033[1m'
    NC=$'\033[0m'

    MODE_FILE="/var/lib/azd/operation-mode"
    AUDIT_LOG="/var/log/azd/audit.log"

    sudo mkdir -p /var/lib/azd /var/log/azd

    CURRENT_MODE="forensic"
    if [ -f "$MODE_FILE" ]; then
      CURRENT_MODE=$(cat "$MODE_FILE")
    fi

    audit_log() {
      local action="$1"
      local details="$2"
      local timestamp
      timestamp=$(date -u +%Y-%m-%dT%H:%M:%SZ)
      local user
      user=$(whoami)
      local entry="[$timestamp] USER=$user ACTION=$action $details"

      echo "$entry" | sudo tee -a "$AUDIT_LOG" > /dev/null
      logger -t azd-mode "$entry"
    }

    case "''${1:-}" in
      forensic)
        local prev_mode="$CURRENT_MODE"
        echo "forensic" | sudo tee "$MODE_FILE" > /dev/null
        audit_log "MODE_CHANGE" "FROM=$prev_mode TO=forensic REASON=user_request"
        printf '%s\n' ""
        printf '%s\n' "''${GREEN}╔═══════════════════════════════════════╗''${NC}"
        printf '%s\n' "''${GREEN}║   MODE: FORENSIC (read-only)         ║''${NC}"
        printf '%s\n' "''${GREEN}║   Disks mount read-only by default   ║''${NC}"
        printf '%s\n' "''${GREEN}║   Evidence integrity preserved       ║''${NC}"
        printf '%s\n' "''${GREEN}╚═══════════════════════════════════════╝''${NC}"
        printf '%s\n' ""
        printf '%s\n' "''${CYAN}[audit]''${NC} Mode change logged to $AUDIT_LOG"
        ;;
      repair)
        printf '%s\n' ""
        printf '%s\n' "''${YELLOW}╔═══════════════════════════════════════════════════════╗''${NC}"
        printf '%s\n' "''${YELLOW}║  WARNING: Switching to REPAIR mode                   ║''${NC}"
        printf '%s\n' "''${YELLOW}║  Disks will mount READ-WRITE                         ║''${NC}"
        printf '%s\n' "''${YELLOW}║  All actions are LOGGED and AUDITABLE                ║''${NC}"
        printf '%s\n' "''${YELLOW}╚═══════════════════════════════════════════════════════╝''${NC}"
        printf '%s\n' ""
        read -p "Reason for switching to repair mode: " reason
        if [ -z "$reason" ]; then
          printf '%s\n' "''${RED}[azd-mode]''${NC} A reason is REQUIRED for audit trail."
          exit 1
        fi
        read -p "Confirm switch to REPAIR mode? (yes/no): " confirm
        if [ "$confirm" = "yes" ]; then
          local prev_mode="$CURRENT_MODE"
          echo "repair" | sudo tee "$MODE_FILE" > /dev/null
          audit_log "MODE_CHANGE" "FROM=$prev_mode TO=repair REASON=$reason"
          printf '%s\n' ""
          printf '%s\n' "''${RED}╔═══════════════════════════════════════╗''${NC}"
          printf '%s\n' "''${RED}║   MODE: REPAIR (read-write)          ║''${NC}"
          printf '%s\n' "''${RED}║   All actions logged for audit       ║''${NC}"
          printf '%s\n' "''${RED}╚═══════════════════════════════════════╝''${NC}"
          printf '%s\n' ""
          printf '%s\n' "''${CYAN}[audit]''${NC} Mode change logged: reason='$reason'"
        else
          printf '%s\n' "Cancelled. Staying in $CURRENT_MODE mode."
          audit_log "MODE_CHANGE_CANCELLED" "ATTEMPTED=repair REASON=$reason"
        fi
        ;;
      log)
        printf '%s\n' ""
        printf '%s\n' "''${BOLD}Audit Log:''${NC}"
        printf '%s\n' "──────────────────────────────────────────────"
        if [ -f "$AUDIT_LOG" ]; then
          sudo cat "$AUDIT_LOG"
        else
          echo "No audit entries yet."
        fi
        printf '%s\n' ""
        ;;
      status|"")
        printf '%s\n' ""
        if [ "$CURRENT_MODE" = "forensic" ]; then
          printf '%s\n' "''${GREEN}Current mode: FORENSIC (read-only)''${NC}"
        else
          printf '%s\n' "''${RED}Current mode: REPAIR (read-write)''${NC}"
        fi
        printf '%s\n' ""
        printf '%s\n' "Commands:"
        printf '%s\n' "  azd mode forensic   Switch to forensic mode"
        printf '%s\n' "  azd mode repair     Switch to repair mode (requires reason)"
        printf '%s\n' "  azd mode log        View audit log of all mode changes"
        printf '%s\n' ""
        ;;
      *)
        printf '%s\n' "Unknown mode: $1"
        printf '%s\n' "Usage: azd mode forensic|repair|status|log"
        exit 1
        ;;
    esac
  '';

in {
  config = mkIf cfg.enable {
    environment.systemPackages = [
      azd-mount
      azd-mode
    ];

    # Ensure audit log directory exists and is append-only
    systemd.tmpfiles.rules = [
      "d /var/log/azd 0750 root wheel -"
      "d /var/lib/azd 0755 root wheel -"
    ];

    # Make audit log append-only after first boot
    systemd.services.azd-audit-seal = {
      description = "Seal Azdart audit log (append-only)";
      after = [ "local-fs.target" ];
      wantedBy = [ "multi-user.target" ];
      serviceConfig = {
        Type = "oneshot";
        ExecStart = "${pkgs.e2fsprogs}/bin/chattr +a /var/log/azd/audit.log";
        RemainAfterExit = true;
      };
    };
  };
}
