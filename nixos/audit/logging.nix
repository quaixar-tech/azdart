{ config, lib, pkgs, ... }:

with lib;

let
  cfg = config.azd.audit;
in {
  config = mkIf cfg.enable {
    # Linux Audit Framework
    security.auditd.enable = true;
    security.audit = {
      enable = true;
      rules = [
        # Monitor evidence access
        "-w /evidence -p rwxa -k evidence_access"
        # Monitor configuration changes
        "-w /etc/nixos -p wa -k config_change"
        # Monitor mount operations
        "-a always,exit -F arch=b64 -S mount -S umount2 -k mount_ops"
        # Monitor network connections
        "-a always,exit -F arch=b64 -S connect -S accept -k network_ops"
      ];
    };

    # Persistent journald
    services.journald = {
      extraConfig = ''
        Storage=persistent
        Compress=yes
        Seal=yes
        MaxRetentionSec=1year
      '';
    };
  };
}
