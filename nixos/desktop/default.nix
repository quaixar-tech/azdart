{ config, lib, pkgs, ... }:

with lib;

let
  cfg = config.azd.desktop;
  networkCheckScript = pkgs.writeShellScript "azdart-network-check" ''
    sleep 4

    VPN_CONFIGURED=false
    if [ -d /etc/wireguard ] && ls /etc/wireguard/*.conf >/dev/null 2>&1; then
      VPN_CONFIGURED=true
    fi

    KILLSWITCH_FILE="/var/lib/azd/killswitch"

    if [ "$VPN_CONFIGURED" = "true" ]; then
      VPN_ACTIVE=false
      if ${pkgs.iproute2}/bin/ip -br link | ${pkgs.gnugrep}/bin/grep -qE "^(wg|tun)"; then
        VPN_ACTIVE=true
      fi
      if [ "$VPN_ACTIVE" = "false" ]; then
        choice=$(${pkgs.gnome.zenity}/bin/zenity --list --radiolist \
          --title="Azdart — VPN" \
          --text="VPN configured but not connected.\nWhat do you want to do?" \
          --column="" --column="Option" \
          TRUE  "Connect VPN" \
          FALSE "Browse without VPN" \
          --width=400 --height=250 2>/dev/null) || true
        case "$choice" in
          "Connect VPN")
            CONF=$(ls /etc/wireguard/*.conf 2>/dev/null | head -1)
            IFACE=$(basename "$CONF" .conf)
            ${pkgs.xfce.xfce4-terminal}/bin/xfce4-terminal -e "bash -c 'sudo ${pkgs.wireguard-tools}/bin/wg-quick up $IFACE && echo && echo VPN connected. && sleep 3'"
            ;;
        esac
      fi
    else
      if [ -f "$KILLSWITCH_FILE" ] && [ "$(cat "$KILLSWITCH_FILE")" = "on" ]; then
        return 0 2>/dev/null || exit 0
      fi

      choice=$(${pkgs.gnome.zenity}/bin/zenity --list --radiolist \
        --title="Azdart — Network" \
        --text="No VPN configured.\nTraffic is protected by firewall + DNS over TLS,\nbut not encrypted through a VPN tunnel." \
        --column="" --column="Option" \
        TRUE  "Continue without VPN" \
        FALSE "Configure WireGuard VPN" \
        --width=450 --height=250 2>/dev/null) || true
      case "$choice" in
        "Configure WireGuard VPN")
          ${pkgs.coreutils}/bin/mkdir -p /tmp/azd-vpn-template
          cat > /tmp/azd-vpn-template/instructions.txt << 'TMPL'
[Interface]
PrivateKey = <your-private-key>
Address = 10.0.0.2/24
DNS = 1.1.1.1

[Peer]
PublicKey = <server-public-key>
Endpoint = vpn.example.com:51820
AllowedIPs = 0.0.0.0/0
PersistentKeepalive = 25

# Save this file as /etc/wireguard/azd-vpn.conf
# Then run: sudo wg-quick up azd-vpn
TMPL
          ${pkgs.xfce.xfce4-terminal}/bin/xfce4-terminal -e "bash -c 'cat /tmp/azd-vpn-template/instructions.txt && echo && sudo nano /etc/wireguard/azd-vpn.conf'"
          ;;
      esac
    fi
  '';

  wallpaperScript = pkgs.writeShellScript "azdart-set-wallpaper" ''
    for _i in 1 2 3 4 5 6 7 8 9 10; do
      PROPS=$(${pkgs.xfce.xfconf}/bin/xfconf-query -c xfce4-desktop -l 2>/dev/null | ${pkgs.gnugrep}/bin/grep last-image)
      if [ -n "$PROPS" ]; then
        echo "$PROPS" | while read -r prop; do
          ${pkgs.xfce.xfconf}/bin/xfconf-query -c xfce4-desktop -p "$prop" -s "/etc/azdart/wallpaper.png"
        done
        exit 0
      fi
      sleep 1
    done
  '';
in {
  imports = [ ./forensic-menu.nix ];

  options.azd.desktop = {
    enable = mkEnableOption "XFCE graphical desktop";
  };

  config = mkIf cfg.enable {
    services.xserver = {
      enable = true;
      desktopManager.xfce.enable = true;
      displayManager.lightdm = {
        enable = true;
        greeters.gtk = {
          enable = true;
          extraConfig = ''
            background = /etc/azdart/wallpaper-login.png
            user-background = false
          '';
        };
      };
    };

    environment.etc."azdart/wallpaper.png".source = ../../assets/wallpaper.png;
    environment.etc."azdart/wallpaper-login.png".source = ../../assets/wallpaper-login.png;

    environment.etc."xdg/autostart/azdart-network-check.desktop".text = ''
      [Desktop Entry]
      Type=Application
      Name=Azdart Network Check
      Exec=${networkCheckScript}
      NoDisplay=true
      X-XFCE-Autostart-Override=true
    '';

    environment.etc."xdg/autostart/azdart-wallpaper.desktop".text = ''
      [Desktop Entry]
      Type=Application
      Name=Azdart Wallpaper
      Exec=${wallpaperScript}
      NoDisplay=true
      X-XFCE-Autostart-Override=true
    '';

    hardware.pulseaudio.enable = lib.mkForce false;
    security.rtkit.enable = true;
    services.pipewire = {
      enable = true;
      alsa.enable = true;
      pulse.enable = true;
    };

    environment.systemPackages = with pkgs; [
      gnome.zenity
      vscodium
      xfce.xfce4-terminal
      xfce.thunar
      firefox-esr
      tor-browser
      xfce.xfce4-screenshooter
      evince
      feh
      xfce.mousepad
    ];

    fonts.packages = with pkgs; [
      noto-fonts
      noto-fonts-color-emoji
      liberation_ttf
      dejavu_fonts
      font-awesome
    ];
  };
}
