{ config, lib, pkgs, ... }:

with lib;

let
  cfg = config.azd;
in {
  imports = [
    ./boot.nix
    ./networking.nix
    ./users.nix
    ./nix-settings.nix
    ./operation-mode.nix
  ];

  options.azd = {
    enable = mkEnableOption "Azdart forensic infrastructure";

    hostname = mkOption {
      type = types.str;
      default = "azdart";
      description = "System hostname";
    };
  };

  config = mkIf cfg.enable {
    networking.hostName = cfg.hostname;

    # UTC for forensic timestamp consistency
    time.timeZone = "UTC";

    i18n.defaultLocale = "en_US.UTF-8";

    environment.systemPackages = with pkgs; [
      (callPackage ../../cli {})   # azd CLI
      (lib.lowPrio vim)
      nano
      git
      tmux
      htop
      tree
      file
      gnupg
      pinentry-curses
      cryptsetup
      lvm2
      parted
      smartmontools
      pciutils
      usbutils
      jq
    ];

    # Minimal attack surface
    services.avahi.enable = false;
    services.printing.enable = false;

    system.nixos.distroName = "Azdart";
    system.nixos.label = "Azdart";
    system.stateVersion = "24.05";
  };
}
