{ config, lib, pkgs, ... }:

with lib;

let
  cfg = config.azd.evidence;

  azd-sign = pkgs.writeShellScriptBin "azd-sign" ''
    set -euo pipefail

    FILE="$1"
    CASE_ID="''${2:-unknown}"

    if [ ! -f "$FILE" ]; then
      echo "Error: file not found: $FILE" >&2
      exit 1
    fi

    HASH=$(${pkgs.coreutils}/bin/sha256sum "$FILE" | cut -d' ' -f1)

    ${pkgs.gnupg}/bin/gpg --armor --detach-sign --output "''${FILE}.sig" "$FILE"

    echo "$(date -u +%Y-%m-%dT%H:%M:%SZ) SIGN case=$CASE_ID file=$FILE hash=$HASH" \
      >> "${toString cfg.path}/.audit.log"

    echo "Signed: $FILE"
    echo "Hash:   $HASH"
    echo "Sig:    ''${FILE}.sig"
  '';
in {
  config = mkIf (cfg.enable && cfg.signing) {
    environment.systemPackages = [ azd-sign ];
  };
}
