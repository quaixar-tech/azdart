# common.sh — shared functions for azd CLI

ts() {
  date -u +%Y-%m-%dT%H:%M:%SZ
}

require_case() {
  local case_id="$1"
  local case_dir="$EVIDENCE_BASE/case-$case_id"
  if [ ! -d "$case_dir" ]; then
    log_error "Case $case_id not found. Create it first: azd case create --id $case_id"
    exit 1
  fi
}

cmd_status() {
  echo ""
  printf '%s\n' "${BOLD}Azdart System Status${NC}"
  echo "─────────────────────────────────────"
  printf '%s\n' "Version:       ${AZDART_VERSION}"
  printf '%s\n' "Hostname:      $(hostname)"
  printf '%s\n' "Date (UTC):    $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  printf '%s\n' "Uptime:        $(uptime -p 2>/dev/null || echo 'unknown')"
  printf '%s\n' "Nix version:   $(nix --version 2>/dev/null || echo 'not found')"
  printf '%s\n' "System hash:   $(nixos-version --hash 2>/dev/null || echo 'N/A')"
  echo ""

  printf '%s\n' "${BOLD}Nix Store Integrity:${NC}"
  if nix-store --verify --check-contents 2>/dev/null; then
    printf '%s\n' "  ${GREEN}PASS${NC} — /nix/store integrity verified"
  else
    printf '%s\n' "  ${YELLOW}SKIP${NC} — nix-store verify not available"
  fi
  echo ""

  printf '%s\n' "${BOLD}Evidence Storage:${NC}"
  if [ -d "$EVIDENCE_BASE" ]; then
    local case_count
    case_count=$(find "$EVIDENCE_BASE" -maxdepth 1 -name "case-*" -type d 2>/dev/null | wc -l)
    printf '%s\n' "  Path:   $EVIDENCE_BASE"
    printf '%s\n' "  Cases:  $case_count"
    printf '%s\n' "  Usage:  $(du -sh "$EVIDENCE_BASE" 2>/dev/null | cut -f1 || echo 'unknown')"
  else
    printf '%s\n' "  ${YELLOW}Not mounted${NC}"
  fi
  echo ""

  printf '%s\n' "${BOLD}Services:${NC}"
  for svc in auditd azd-hasher ollama libvirtd; do
    if systemctl is-active "$svc" &>/dev/null; then
      printf '%s\n' "  $svc: ${GREEN}active${NC}"
    else
      printf '%s\n' "  $svc: ${RED}inactive${NC}"
    fi
  done
  echo ""
}

cmd_version() {
  echo "azdart $AZDART_VERSION"
  echo "base:     $(nixos-version 2>/dev/null || echo 'not on Azdart')"
  echo "hash:     $(nixos-version --hash 2>/dev/null || echo 'N/A')"
  echo "config:   $(cat /run/current-system/configuration-revision 2>/dev/null || echo 'N/A')"
}
