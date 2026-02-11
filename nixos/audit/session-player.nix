{ config, lib, pkgs, ... }:

let
  cfg = config.azd.audit;

  sessionRecorder = pkgs.writeShellScript "azd-session-record" ''
    PROMPT_COMMAND='azd_record_command'

    azd_record_command() {
      local exit_code=$?
      local cmd=$(history 1 | sed 's/^[ ]*[0-9]*[ ]*//')
      local timestamp=$(date -u +%Y-%m-%dT%H:%M:%S.%NZ)
      local working_dir=$(pwd)
      local session_file="/var/log/azd/session-$(date +%Y%m%d).jsonl"

      mkdir -p /var/log/azd 2>/dev/null

      ${pkgs.jq}/bin/jq -n \
        --arg ts "$timestamp" \
        --arg cmd "$cmd" \
        --arg exit_code "$exit_code" \
        --arg cwd "$working_dir" \
        --arg user "$(whoami)" \
        --arg case_id "''${AZD_CASE_ID:-none}" \
        '{timestamp: $ts, command: $cmd, exit_code: $exit_code, cwd: $cwd, user: $user, case_id: $case_id}' \
        >> "$session_file"
    }
  '';
in
{
  options.azd.audit.sessionPlayer = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = "Record each command with full context in signed JSON";
    };
  };

  config = lib.mkIf (cfg.enable && cfg.sessionPlayer.enable) {
    environment.etc."profile.d/azd-session.sh".source = sessionRecorder;

    systemd.timers."azd-session-sign" = {
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = "hourly";
        Persistent = true;
      };
    };

    systemd.services."azd-session-sign" = {
      script = ''
        for f in /var/log/azd/session-*.jsonl; do
          if [ -f "$f" ] && [ ! -f "$f.sig" ]; then
            ${pkgs.gnupg}/bin/gpg --detach-sign --armor "$f" 2>/dev/null || true
          fi
        done
      '';
      serviceConfig.Type = "oneshot";
    };
  };
}
