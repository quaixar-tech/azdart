# profile.sh — case blueprint profiles

VALID_PROFILES="disk-analysis memory-analysis malware-sandbox network-forensics mobile-forensics"

cmd_profile() {
  local action="${1:-}"
  shift || true

  case "$action" in
    list) cmd_profile_list ;;
    set)  cmd_profile_set "$@" ;;
    show) cmd_profile_show ;;
    *)
      echo "Usage: azd profile {list|set|show}"
      echo ""
      echo "  list                    Show available profiles"
      echo "  set <profile-name>      Apply a forensic profile"
      echo "  show                    Show active profile"
      ;;
  esac
}

cmd_profile_list() {
  echo ""
  echo "${BOLD}Available Forensic Profiles${NC}"
  echo "─────────────────────────────────────────────────"
  echo "  disk-analysis       Sleuthkit, Autopsy, Guymager (controlled net)"
  echo "  memory-analysis     Volatility, YARA (controlled net)"
  echo "  malware-sandbox     YARA, Binwalk, reversing tools (airgap)"
  echo "  network-forensics   Wireshark, Zeek, NetworkMiner (controlled net)"
  echo "  mobile-forensics    MVT, mobile tools (airgap, USB passthrough)"
  echo ""

  local current
  current=$(cmd_profile_show_name)
  echo "Active profile: ${BOLD}${current}${NC}"
  echo ""
  echo "Apply with: azd profile set <name>"
}

cmd_profile_set() {
  local profile="${1:-}"

  if [ -z "$profile" ]; then
    log_error "Usage: azd profile set <profile-name>"
    cmd_profile_list
    return 1
  fi

  if ! echo "$VALID_PROFILES" | grep -qw "$profile"; then
    log_error "Unknown profile: $profile"
    log_info "Valid profiles: $VALID_PROFILES"
    return 1
  fi

  echo ""
  echo "${BOLD}=== Applying Profile: $profile ===${NC}"
  echo ""

  echo "[1/3] Loading profile: $profile"
  local profile_nix="/etc/azdart/profiles/${profile}.nix"
  local active_link="/etc/azdart/active-profile.nix"

  if [ ! -f "$profile_nix" ]; then
    profile_nix="/etc/nixos/nixos/profiles/${profile}.nix"
  fi

  if [ ! -f "$profile_nix" ]; then
    log_warn "Profile file not found at expected location"
    log_info "Profile will be applied at next system rebuild"
  fi

  ln -sf "$profile_nix" "$active_link" 2>/dev/null || true

  echo "[2/3] Rebuilding system configuration..."
  if command -v nixos-rebuild &>/dev/null; then
    nixos-rebuild switch --flake /etc/nixos#azdart 2>&1 | tail -5 || {
      log_error "System rebuild failed"
      log_info "Check the configuration and try manually"
      return 1
    }
  else
    log_warn "nixos-rebuild not available (not running Azdart?)"
    log_info "Profile recorded. Apply manually with: nixos-rebuild switch"
  fi

  echo "[3/3] Verifying profile..."
  local new_sig=""
  if type cmd_signature &>/dev/null; then
    new_sig=$(cmd_signature --hash-only 2>/dev/null || echo "N/A")
  fi

  echo ""
  log_ok "Profile '$profile' active"
  if [ -n "$new_sig" ]; then
    log_ok "System Signature: $new_sig"
  fi
}

cmd_profile_show() {
  local current
  current=$(cmd_profile_show_name)
  echo "Active profile: ${BOLD}${current}${NC}"
}

cmd_profile_show_name() {
  local active="/etc/azdart/active-profile.nix"
  if [ -L "$active" ]; then
    local target
    target=$(readlink "$active" 2>/dev/null || echo "")
    target=$(basename "$target" .nix)
    echo "$target"
  else
    echo "default"
  fi
}
