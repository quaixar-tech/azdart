# wizard.sh — interactive case configuration wizard

cmd_init() {
  ensure_gpg_key || return 1

  echo ""
  echo "${BOLD}=== Azdart Case Configuration Wizard ===${NC}"
  echo ""

  read -p "Case ID (e.g. 2025-001): " wizard_case_id
  if [ -z "$wizard_case_id" ]; then
    log_error "Case ID is required"
    return 1
  fi

  local case_dir="$EVIDENCE_BASE/case-$wizard_case_id"
  if [ -d "$case_dir" ]; then
    log_error "Case $wizard_case_id already exists"
    return 1
  fi

  echo ""
  echo "What type of analysis will you perform?"
  echo "  1) Disk / forensic image"
  echo "  2) RAM memory"
  echo "  3) Malware"
  echo "  4) Network / traffic"
  echo "  5) Mobile"
  read -p "Select [1-5]: " case_type_num

  local case_type="general"
  local profile=""
  case "$case_type_num" in
    1) case_type="disk";    profile="disk-analysis" ;;
    2) case_type="memory";  profile="memory-analysis" ;;
    3) case_type="malware"; profile="malware-sandbox" ;;
    4) case_type="network"; profile="network-forensics" ;;
    5) case_type="mobile";  profile="mobile-forensics" ;;
    *) log_warn "Invalid selection, using default profile" ;;
  esac

  echo ""
  echo "Does the analysis require network access?"
  echo "  1) No — total airgap (recommended for malware)"
  echo "  2) Yes — controlled mode (DNS and updates only)"
  read -p "Select [1-2]: " network_choice

  local net_mode="controlled"
  case "$network_choice" in
    1) net_mode="airgap" ;;
    2) net_mode="controlled" ;;
  esac

  echo ""
  echo "Do you need commercial tools in a VM?"
  echo "  1) No"
  echo "  2) Yes — EnCase"
  echo "  3) Yes — FTK Imager"
  read -p "Select [1-3]: " vm_need

  local vm_enable="false"
  local vm_preserve="false"
  if [ "$vm_need" != "1" ]; then
    vm_enable="true"
    echo ""
    echo "Preserve VM as evidence on case close?"
    echo "  1) No — ephemeral (destroyed)"
    echo "  2) Yes — freeze as case artifact"
    read -p "Select [1-2]: " vm_pres_choice
    [ "$vm_pres_choice" = "2" ] && vm_preserve="true"
  fi

  echo ""
  echo "Activate AI assistant? (triage only, NOT evidence)"
  echo "  1) No"
  echo "  2) Yes"
  read -p "Select [1-2]: " ai_choice

  local ai_enable="false"
  [ "$ai_choice" = "2" ] && ai_enable="true"

  echo ""
  echo "${BOLD}--- Summary ---${NC}"
  echo "  Case ID:     $wizard_case_id"
  echo "  Type:        $case_type"
  echo "  Profile:     ${profile:-default}"
  echo "  Network:     $net_mode"
  echo "  VM:          $vm_enable"
  echo "  VM preserve: $vm_preserve"
  echo "  AI:          $ai_enable"
  echo ""
  read -p "Proceed? [Y/n]: " confirm
  if [ "${confirm,,}" = "n" ]; then
    log_info "Cancelled"
    return 0
  fi

  echo ""
  echo "[1/5] Creating case..."
  case_create --id "$wizard_case_id" --type "$case_type"

  echo "[2/5] Generating Genesis Certificate..."
  cmd_genesis "$wizard_case_id"

  if [ -n "$profile" ]; then
    echo "[3/5] Applying forensic profile: $profile"
    cmd_profile_set "$profile" 2>/dev/null || log_warn "Profile apply deferred to manual system rebuild"
  else
    echo "[3/5] Using default profile"
  fi

  echo "[4/5] Generating case configuration record..."
  local config_file="$case_dir/case-config.json"
  jq -n \
    --arg case_id "$wizard_case_id" \
    --arg case_type "$case_type" \
    --arg profile "${profile:-default}" \
    --arg net_mode "$net_mode" \
    --arg vm_enable "$vm_enable" \
    --arg vm_preserve "$vm_preserve" \
    --arg ai_enable "$ai_enable" \
    --arg ts "$(date -u +%Y-%m-%dT%H:%M:%SZ)" \
    --arg system_sig "$(cmd_signature --hash-only 2>/dev/null || echo 'N/A')" \
    '{
      case_id: $case_id,
      type: $case_type,
      profile: $profile,
      network_mode: $net_mode,
      vm_enabled: $vm_enable,
      vm_preserve: $vm_preserve,
      ai_enabled: $ai_enable,
      created: $ts,
      system_signature: $system_sig
    }' > "$config_file"

  gpg --detach-sign --armor "$config_file" 2>/dev/null || true

  echo "[5/5] Recording in analysis chain of custody..."
  azd-custody access "$wizard_case_id" "wizard-init:type=$case_type,profile=${profile:-default}" 2>/dev/null || true

  echo ""
  log_ok "Case $wizard_case_id ready for analysis"
  log_ok "Configuration: $config_file"
  log_ok "Profile: ${profile:-default} | Network: $net_mode"
  echo ""
  log_info "Next steps:"
  echo "  azd verify --evidence <file> --case $wizard_case_id"
  echo "  azd session status"
  echo "  azd case status --id $wizard_case_id"
}
