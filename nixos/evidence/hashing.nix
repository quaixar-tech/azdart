{ config, lib, pkgs, ... }:

with lib;

let
  cfg = config.azd.evidence;

  azd-hasher = pkgs.writeShellScriptBin "azd-hasher" ''
    set -euo pipefail

    EVIDENCE_PATH="${toString cfg.path}"
    HASH_ALGO="${cfg.autoHash}"

    hash_file() {
      local file="$1"
      local hash_file="''${file}.''${HASH_ALGO}"

      if [ ! -f "$hash_file" ] || [ "$file" -nt "$hash_file" ]; then
        ${pkgs.coreutils}/bin/''${HASH_ALGO}sum "$file" > "$hash_file"
        echo "$(date -u +%Y-%m-%dT%H:%M:%SZ) HASH $file -> $(cat "$hash_file")" \
          >> "$EVIDENCE_PATH/.audit.log"
      fi
    }

    export -f hash_file
    export EVIDENCE_PATH HASH_ALGO

    ${pkgs.inotify-tools}/bin/inotifywait -m -r \
      -e create -e modify -e moved_to \
      --format '%w%f' \
      "$EVIDENCE_PATH" | while read -r file; do
        if [ -f "$file" ] && [[ ! "$file" =~ \.(sha256|sha512|sha3-256|sig|log)$ ]]; then
          hash_file "$file"
        fi
      done
  '';
in {
  config = mkIf cfg.enable {
    systemd.services.azd-hasher = {
      description = "Azdart Evidence Auto-Hasher";
      after = [ "local-fs.target" ];
      wantedBy = [ "multi-user.target" ];
      serviceConfig = {
        ExecStart = "${azd-hasher}/bin/azd-hasher";
        Restart = "always";
        RestartSec = 5;
      };
    };

    environment.systemPackages = [ azd-hasher ];
  };
}
