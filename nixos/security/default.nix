{ config, lib, pkgs, ... }:

with lib;

let
  cfg = config.azd.security;
in {
  options.azd.security = {
    enable = mkEnableOption "Azd security hardening and tool isolation";

    isolation = mkOption {
      type = types.enum [ "firejail" "bubblewrap" "none" ];
      default = "firejail";
      description = "Sandboxing backend for forensic tools";
    };
  };

  config = mkIf cfg.enable {
    # Firejail sandboxing
    programs.firejail.enable = (cfg.isolation == "firejail");

    environment.systemPackages = with pkgs; [
      bubblewrap
    ];

    # AppArmor (packages are pulled in automatically by the module)
    security.apparmor = {
      enable = true;
    };

    # Prevent core dumps (evidence leakage)
    security.pam.loginLimits = [
      { domain = "*"; type = "hard"; item = "core"; value = "0"; }
    ];

    # tmpfs for volatile sandboxing
    fileSystems."/tmp" = {
      device = "none";
      fsType = "tmpfs";
      options = [ "defaults" "size=4G" "mode=1777" "nosuid" "nodev" ];
    };
  };
}
