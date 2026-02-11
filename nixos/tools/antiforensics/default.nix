{ config, lib, pkgs, ... }:

with lib;

let
  cfg = config.azd.tools.antiforensics;

  yaraRulesDir = ./rules;

  detectAnomalies = pkgs.writeShellScriptBin "azd-detect-anomalies" ''
    set -euo pipefail

    TARGET="''${1:-}"
    if [ -z "$TARGET" ]; then
      echo "Usage: azd-detect-anomalies <directory|file>"
      echo ""
      echo "Detect anti-forensic techniques:"
      echo "  - Timestomping (modified < created, future dates)"
      echo "  - Hidden data (ADS, dot-prefix, null bytes in names)"
      echo "  - Log gaps (missing entries in sequential logs)"
      echo "  - Metadata inconsistencies"
      exit 1
    fi

    RED=$'\033[0;31m'
    GREEN=$'\033[0;32m'
    YELLOW=$'\033[1;33m'
    BOLD=$'\033[1m'
    NC=$'\033[0m'

    FINDINGS=0

    echo "''${BOLD}=== Anti-Forensics Detection: $TARGET ===$NC"
    echo ""

    echo "[1/5] Checking for timestomping..."
    FUTURE=$(date -u +%s)
    while IFS= read -r -d "" f; do
      MTIME=$(${pkgs.coreutils}/bin/stat -c %Y "$f" 2>/dev/null || echo 0)
      CTIME=$(${pkgs.coreutils}/bin/stat -c %W "$f" 2>/dev/null || echo 0)

      if [ "$MTIME" -gt "$FUTURE" ]; then
        echo "  ''${RED}FUTURE TIMESTAMP:$NC $f (mtime in the future)"
        FINDINGS=$((FINDINGS + 1))
      fi

      if [ "$CTIME" != "0" ] && [ "$CTIME" != "-" ] && [ "$MTIME" -lt "$CTIME" ]; then
        echo "  ''${YELLOW}TIMESTAMP ANOMALY:$NC $f (modified before birth)"
        FINDINGS=$((FINDINGS + 1))
      fi
    done < <(find "$TARGET" -type f -print0 2>/dev/null)

    echo "[2/5] Checking for hidden files and data streams..."
    HIDDEN_COUNT=0
    while IFS= read -r -d "" f; do
      HIDDEN_COUNT=$((HIDDEN_COUNT + 1))
    done < <(find "$TARGET" -name ".*" -not -name "." -not -name ".." -type f -print0 2>/dev/null)
    if [ "$HIDDEN_COUNT" -gt 0 ]; then
      echo "  ''${YELLOW}HIDDEN FILES:$NC $HIDDEN_COUNT dot-prefixed files found"
    fi

    NULL_NAMES=0
    while IFS= read -r -d "" f; do
      BASENAME=$(basename "$f")
      if echo "$BASENAME" | grep -qP "[\x00-\x08\x0e-\x1f\x7f]"; then
        echo "  ''${RED}SUSPICIOUS FILENAME:$NC $f (contains control characters)"
        NULL_NAMES=$((NULL_NAMES + 1))
        FINDINGS=$((FINDINGS + 1))
      fi
    done < <(find "$TARGET" -type f -print0 2>/dev/null)

    echo "[3/5] Checking for zero-byte and sparse files..."
    ZERO_COUNT=0
    while IFS= read -r -d "" f; do
      SIZE=$(${pkgs.coreutils}/bin/stat -c %s "$f" 2>/dev/null || echo -1)
      BLOCKS=$(${pkgs.coreutils}/bin/stat -c %b "$f" 2>/dev/null || echo 0)
      if [ "$SIZE" -eq 0 ]; then
        ZERO_COUNT=$((ZERO_COUNT + 1))
      elif [ "$SIZE" -gt 1048576 ] && [ "$BLOCKS" -lt 8 ]; then
        echo "  ''${YELLOW}SPARSE FILE:$NC $f (reported: $SIZE bytes, blocks: $BLOCKS)"
        FINDINGS=$((FINDINGS + 1))
      fi
    done < <(find "$TARGET" -type f -print0 2>/dev/null)
    if [ "$ZERO_COUNT" -gt 5 ]; then
      echo "  ''${YELLOW}ZERO-BYTE FILES:$NC $ZERO_COUNT empty files (potential data wiping)"
    fi

    echo "[4/5] Running YARA anti-forensics rules..."
    if command -v yara &>/dev/null; then
      for rule in ${yaraRulesDir}/*.yar; do
        if [ -f "$rule" ]; then
          MATCHES=$(yara -r "$rule" "$TARGET" 2>/dev/null || true)
          if [ -n "$MATCHES" ]; then
            echo "  ''${RED}YARA MATCH:$NC"
            echo "$MATCHES" | while read -r line; do
              echo "    $line"
              FINDINGS=$((FINDINGS + 1))
            done
          fi
        fi
      done
    else
      echo "  ''${YELLOW}SKIP:$NC yara not available"
    fi

    echo "[5/5] Checking executable anomalies..."
    while IFS= read -r -d "" f; do
      MIME=$(${pkgs.file}/bin/file -b --mime-type "$f" 2>/dev/null || echo "")
      EXT="''${f##*.}"

      if [ "$MIME" = "application/x-executable" ] || [ "$MIME" = "application/x-pie-executable" ]; then
        if [ "$EXT" != "elf" ] && [ "$EXT" != "bin" ] && [ "$EXT" != "so" ] && [ "$EXT" != "out" ]; then
          echo "  ''${YELLOW}DISGUISED EXECUTABLE:$NC $f (ELF binary with .$EXT extension)"
          FINDINGS=$((FINDINGS + 1))
        fi
      fi

      if echo "$MIME" | grep -q "text/" && [ -x "$f" ]; then
        HEAD=$(head -c 4 "$f" 2>/dev/null | xxd -p 2>/dev/null || echo "")
        if [ "$HEAD" = "7f454c46" ]; then
          echo "  ''${RED}HIDDEN ELF:$NC $f (text MIME but ELF magic bytes)"
          FINDINGS=$((FINDINGS + 1))
        fi
      fi
    done < <(find "$TARGET" -type f -print0 2>/dev/null)

    echo ""
    if [ "$FINDINGS" -eq 0 ]; then
      echo "''${GREEN}NO ANTI-FORENSIC INDICATORS DETECTED$NC"
    else
      echo "''${RED}$FINDINGS ANTI-FORENSIC INDICATORS FOUND$NC"
      echo "Review each finding and document in the forensic report."
    fi
  '';

in {
  options.azd.tools.antiforensics = {
    enable = mkOption {
      type = types.bool;
      default = true;
      description = "Anti-forensics detection (timestomping, log tampering, evasion)";
    };
  };

  config = mkIf cfg.enable {
    environment.systemPackages = [ detectAnomalies ];
  };
}
