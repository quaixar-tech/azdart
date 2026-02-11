{ config, lib, pkgs, ... }:

with lib;

let
  cfg = config.azd.audit;

  seal-logs = pkgs.writeShellScriptBin "azd-seal-logs" ''
    set -euo pipefail

    LOG_DIR="/var/log/azd"
    mkdir -p "$LOG_DIR"

    for logfile in "$LOG_DIR"/*.log; do
      if [ -f "$logfile" ]; then
        chattr +a "$logfile" 2>/dev/null || true
      fi
    done

    echo "Logs sealed as append-only in $LOG_DIR"
  '';
in {
  config = mkIf (cfg.enable && cfg.immutable) {
    systemd.tmpfiles.rules = [
      "d /var/log/azd 0750 root root -"
    ];

    environment.systemPackages = [ seal-logs ];

    systemd.services.azd-seal-logs = {
      description = "Seal Azd audit logs as append-only";
      serviceConfig = {
        Type = "oneshot";
        ExecStart = "${seal-logs}/bin/azd-seal-logs";
      };
    };

    systemd.timers.azd-seal-logs = {
      description = "Periodic log sealing";
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnBootSec = "1min";
        OnUnitActiveSec = "5min";
      };
    };
  };
}
