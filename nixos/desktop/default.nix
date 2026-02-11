{ config, lib, pkgs, ... }:

with lib;

let
  cfg = config.azd.desktop;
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
