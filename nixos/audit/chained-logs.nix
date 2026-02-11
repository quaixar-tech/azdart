{ config, lib, pkgs, ... }:

let
  cfg = config.azd.audit;

  chainedLogger = pkgs.writeShellScriptBin "azd-chained-log" ''
    LOG_DIR="/var/log/azd"
    mkdir -p "$LOG_DIR"
    CHAIN_FILE="$LOG_DIR/chain-$(date +%Y%m%d).jsonl"

    if [ -f "$CHAIN_FILE" ] && [ -s "$CHAIN_FILE" ]; then
      PREV_HASH=$(tail -1 "$CHAIN_FILE" | ${pkgs.jq}/bin/jq -r '.hash')
    else
      PREV_HASH="GENESIS-$(sha256sum /run/current-system 2>/dev/null | awk '{print $1}' || echo 'no-system')"
    fi

    EVENT_DATA="$1"
    TIMESTAMP=$(date -u +%Y-%m-%dT%H:%M:%S.%NZ)
    SEQ=$(wc -l < "$CHAIN_FILE" 2>/dev/null || echo 0)

    CURRENT_HASH=$(echo -n "$TIMESTAMP|$EVENT_DATA|$PREV_HASH" | sha256sum | awk '{print $1}')

    ${pkgs.jq}/bin/jq -n \
      --argjson seq "$SEQ" \
      --arg ts "$TIMESTAMP" \
      --arg data "$EVENT_DATA" \
      --arg prev "$PREV_HASH" \
      --arg hash "$CURRENT_HASH" \
      '{seq: $seq, timestamp: $ts, data: $data, prev_hash: $prev, hash: $hash}' \
      >> "$CHAIN_FILE"
  '';
in
{
  options.azd.audit.chainedLogs = {
    enable = lib.mkOption {
      type = lib.types.bool;
      default = true;
      description = ''
        Hash-chained append-only logs.
        Each entry includes the hash of the previous entry.
        Any deletion or reordering breaks the chain and is detectable.
      '';
    };
  };

  config = lib.mkIf (cfg.enable && cfg.chainedLogs.enable) {
    environment.systemPackages = [ chainedLogger ];

    systemd.tmpfiles.rules = [
      "d /var/log/azd 0750 root root -"
    ];
  };
}
