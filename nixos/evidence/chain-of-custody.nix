{ config, lib, pkgs, ... }:

with lib;

let
  cfg = config.azd.evidence;

  azd-custody = pkgs.writeShellScriptBin "azd-custody" ''
    set -euo pipefail

    ACTION="$1"
    CASE_ID="$2"
    CASE_DIR="${toString cfg.path}/case-$CASE_ID"
    CUSTODY_LOG="$CASE_DIR/analysis-chain-of-custody.log"

    ts() { date -u +%Y-%m-%dT%H:%M:%SZ; }

    case "$ACTION" in
      init)
        mkdir -p "$CASE_DIR"/{artifacts,logs,reports,vm,timeline}

        cat > "$CUSTODY_LOG" <<HEADER
# Analysis Process Chain of Custody
# This log documents the ANALYSIS PROCESS, not the original evidence.
# The original evidence chain of custody is maintained by whoever collected it.
# Azdart records what happens AFTER the examiner receives the evidence.
HEADER
        echo "$(ts) INIT case=$CASE_ID user=$(whoami) host=$(hostname)" \
          >> "$CUSTODY_LOG"

        ${pkgs.gnupg}/bin/gpg --clearsign "$CUSTODY_LOG" 2>/dev/null && \
          mv "$CUSTODY_LOG.asc" "$CUSTODY_LOG.signed" || true

        echo "Analysis chain of custody initialized for case $CASE_ID"
        ;;

      access)
        DETAIL="''${3:-no-detail}"
        echo "$(ts) ACCESS case=$CASE_ID user=$(whoami) detail=$DETAIL" \
          >> "$CUSTODY_LOG"
        ;;

      transfer)
        TO_USER="''${3:-unknown}"
        echo "$(ts) TRANSFER case=$CASE_ID from=$(whoami) to=$TO_USER" \
          >> "$CUSTODY_LOG"
        ;;

      seal)
        CASE_HASH=$(find "$CASE_DIR" -type f -not -name ".final-hash*" \
          | sort | xargs ${pkgs.coreutils}/bin/sha256sum \
          | ${pkgs.coreutils}/bin/sha256sum | cut -d' ' -f1)

        echo "$(ts) SEAL case=$CASE_ID final-hash=$CASE_HASH user=$(whoami)" \
          >> "$CUSTODY_LOG"

        echo "$CASE_HASH" > "$CASE_DIR/.final-hash"
        ${pkgs.gnupg}/bin/gpg --armor --detach-sign "$CASE_DIR/.final-hash" 2>/dev/null || true

        echo "Case $CASE_ID sealed. Hash: $CASE_HASH"
        ;;

      receive)
        HASH="''${3:-no-hash}"
        SOURCE="''${4:-unknown}"
        echo "$(ts) EVIDENCE_RECEIVED case=$CASE_ID hash=$HASH source=$SOURCE user=$(whoami)" \
          >> "$CUSTODY_LOG"
        ;;

      *)
        echo "Usage: azd-custody {init|access|transfer|seal|receive} CASE_ID [detail]" >&2
        echo ""
        echo "  init      CASE_ID                Initialize analysis chain of custody"
        echo "  access    CASE_ID [detail]        Record evidence access"
        echo "  transfer  CASE_ID [to_user]       Record custody transfer"
        echo "  seal      CASE_ID                 Seal case with final hash"
        echo "  receive   CASE_ID [hash] [source] Record evidence reception"
        exit 1
        ;;
    esac
  '';
in {
  config = mkIf cfg.enable {
    environment.systemPackages = [ azd-custody ];
  };
}
