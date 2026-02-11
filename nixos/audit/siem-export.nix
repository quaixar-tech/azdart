{ config, lib, pkgs, ... }:

with lib;

let
  cfg = config.azd.audit;
in {
  config = mkIf (cfg.enable && cfg.siem.enable) {
    # Forward audit logs to external SIEM via syslog
    services.rsyslogd = {
      enable = true;
      extraConfig = ''
        # Forward all azd audit events to SIEM
        *.* @@${cfg.siem.endpoint}
      '';
    };
  };
}
