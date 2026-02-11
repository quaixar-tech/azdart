{ config, lib, pkgs, ... }:

with lib;

let
  cfg = config.azd.network;

  # Kill switch script — blocks all traffic if VPN drops
  azd-killswitch = pkgs.writeShellScriptBin "azd-killswitch" ''
    set -euo pipefail

    RED=$'\033[0;31m'
    GREEN=$'\033[0;32m'
    YELLOW=$'\033[1;33m'
    CYAN=$'\033[0;36m'
    BOLD=$'\033[1m'
    NC=$'\033[0m'

    KILLSWITCH_FILE="/var/lib/azd/killswitch"
    AUDIT_LOG="/var/log/azd/audit.log"

    audit_log() {
      local action="$1"
      local details="$2"
      local timestamp
      timestamp=$(date -u +%Y-%m-%dT%H:%M:%SZ)
      local user
      user=$(whoami)
      local entry="[$timestamp] USER=$user ACTION=$action $details"
      sudo mkdir -p /var/log/azd
      echo "$entry" | sudo tee -a "$AUDIT_LOG" > /dev/null
      logger -t azd-killswitch "$entry"
    }

    case "''${1:-}" in
      on)
        printf '%s\n' ""
        printf '%s\n' "''${YELLOW}╔═══════════════════════════════════════════════════════╗''${NC}"
        printf '%s\n' "''${YELLOW}║  KILL SWITCH: Activating                             ║''${NC}"
        printf '%s\n' "''${YELLOW}║  Only VPN traffic will be allowed                    ║''${NC}"
        printf '%s\n' "''${YELLOW}║  ALL other traffic will be BLOCKED                   ║''${NC}"
        printf '%s\n' "''${YELLOW}╚═══════════════════════════════════════════════════════╝''${NC}"
        printf '%s\n' ""

        # nftables rules: only allow traffic through VPN tunnel interfaces
        sudo nft flush ruleset
        sudo nft -f - <<'NFT'
    table inet killswitch {
      chain input {
        type filter hook input priority 0; policy drop;
        iif "lo" accept
        ct state established,related accept
        iifname "tun*" accept
        iifname "wg*" accept
        log prefix "[KILLSWITCH-DROP-IN] " drop
      }
      chain output {
        type filter hook output priority 0; policy drop;
        oif "lo" accept
        ct state established,related accept
        oifname "tun*" accept
        oifname "wg*" accept
        # Allow DHCP (needed to get IP before VPN connects)
        udp dport 67 accept
        udp dport 68 accept
        # Allow WireGuard handshake (UDP to VPN server)
        udp dport 51820 accept
        # Allow OpenVPN handshake
        tcp dport 1194 accept
        udp dport 1194 accept
        log prefix "[KILLSWITCH-DROP-OUT] " drop
      }
      chain forward {
        type filter hook forward priority 0; policy drop;
      }
    }
    NFT

        echo "on" | sudo tee "$KILLSWITCH_FILE" > /dev/null
        audit_log "KILLSWITCH_ON" "All non-VPN traffic blocked"

        printf '%s\n' "''${GREEN}[killswitch]''${NC} Kill switch ACTIVE — only VPN traffic allowed."
        printf '%s\n' "''${CYAN}[killswitch]''${NC} If VPN disconnects, ALL traffic stops."
        ;;

      off)
        printf '%s\n' ""
        printf '%s\n' "''${RED}''${BOLD}WARNING: Disabling kill switch — traffic will flow without VPN.''${NC}"
        read -p "Confirm? (yes/no): " confirm
        if [ "$confirm" != "yes" ]; then
          echo "Cancelled."
          exit 0
        fi

        # Restore NixOS default firewall
        sudo systemctl restart firewall.service 2>/dev/null || \
        sudo systemctl restart nftables.service 2>/dev/null || true

        echo "off" | sudo tee "$KILLSWITCH_FILE" > /dev/null
        audit_log "KILLSWITCH_OFF" "Default firewall restored — traffic flows without VPN"

        printf '%s\n' "''${YELLOW}[killswitch]''${NC} Kill switch disabled. Normal firewall restored."
        ;;

      status)
        printf '%s\n' ""
        if [ -f "$KILLSWITCH_FILE" ] && [ "$(cat "$KILLSWITCH_FILE")" = "on" ]; then
          printf '%s\n' "''${GREEN}Kill switch: ACTIVE''${NC}"
          printf '%s\n' "Only VPN (tun/wg) traffic allowed. All other traffic blocked."
        else
          printf '%s\n' "''${YELLOW}Kill switch: INACTIVE''${NC}"
          printf '%s\n' "Default firewall is active (traffic flows normally)."
        fi

        echo ""
        printf '%s\n' "''${BOLD}VPN interfaces:''${NC}"
        ip -br addr | grep -E "tun|wg" || echo "  No VPN interfaces active"
        printf '%s\n' ""
        ;;

      *)
        echo "Usage: azd killswitch {on|off|status}"
        echo ""
        echo "  on      Block ALL traffic except VPN"
        echo "  off     Restore normal firewall (requires confirmation)"
        echo "  status  Show kill switch and VPN status"
        ;;
    esac
  '';

in {
  options.azd.network = {
    mode = mkOption {
      type = types.enum [ "airgap" "controlled" ];
      default = "controlled";
      description = ''
        Network isolation mode.
        airgap:     no network (malware analysis)
        controlled: DNS and updates only
      '';
    };

    vpn.enable = mkOption {
      type = types.bool;
      default = true;
      description = "Enable VPN (WireGuard + OpenVPN) and kill switch";
    };
  };

  config = {
    # ── Firewall (nftables) ─────────────────────────────
    networking = {
      nftables.enable = true;

      firewall = {
        enable = true;
        allowedTCPPorts = [ ];
        allowedUDPPorts = [ ];
        logReversePathDrops = true;
        logRefusedConnections = true;
      };

      useDHCP = mkDefault (cfg.mode == "controlled");

      # WireGuard kernel module
      wireguard.enable = mkIf cfg.vpn.enable true;
    };

    # ── VPN + Kill Switch ──────────────────────────────
    environment.systemPackages = mkIf cfg.vpn.enable [
      pkgs.wireguard-tools    # wg, wg-quick — primary VPN
      pkgs.openvpn            # OpenVPN — compatibility with corporate VPNs
      azd-killswitch         # Kill switch: block all non-VPN traffic
    ];

    # ── Fail2Ban — brute force protection ──────────────
    services.fail2ban = mkIf (cfg.mode == "controlled") {
      enable = true;
      maxretry = 5;
      bantime = "1h";
    };

    # ── DNS Security ───────────────────────────────────
    services.resolved = mkIf (cfg.mode == "controlled") {
      enable = true;
      dnssec = "true";
      dnsovertls = "true";
    };
  };
}
