# signature.sh — Azdart System Signature

cmd_signature() {
  local hash_only=false
  if [ "${1:-}" = "--hash-only" ]; then
    hash_only=true
  fi

  local nixos_ver=""
  local system_path=""
  local flake_hash=""
  local store_status=""

  if command -v nixos-version &>/dev/null; then
    nixos_ver=$(nixos-version 2>/dev/null || echo "unknown")
  else
    nixos_ver="not-nixos"
  fi

  if [ -L /run/current-system ]; then
    system_path=$(readlink -f /run/current-system)
  else
    system_path="not-available"
  fi

  if [ -f /etc/nixos/flake.lock ]; then
    flake_hash=$(sha256sum /etc/nixos/flake.lock | awk '{print $1}')
  elif [ -f ./flake.lock ]; then
    flake_hash=$(sha256sum ./flake.lock | awk '{print $1}')
  else
    flake_hash="no-flake-lock"
  fi

  local signature
  signature=$(echo -n "${nixos_ver}|${system_path}|${flake_hash}" | sha256sum | awk '{print $1}')

  if [ "$hash_only" = true ]; then
    echo "$signature"
    return 0
  fi

  echo ""
  echo "${BOLD}=== Azdart System Signature ===${NC}"
  echo ""
  echo "  Date:               $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "  Base System:        $nixos_ver"
  echo "  System Profile:     $system_path"
  echo "  Flake Lock Hash:    $flake_hash"
  echo ""
  echo "  ${BOLD}SYSTEM SIGNATURE:     ${CYAN}${signature}${NC}"
  echo ""
  echo "  Include this value in the forensic report."
  echo "  Any examiner with the same flake.lock can verify this system."
  echo ""
}
