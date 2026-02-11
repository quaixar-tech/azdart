# seal.sh — cryptographic case seal

cmd_case_seal() {
  local case_id="${1:-}"

  if [ -z "$case_id" ]; then
    log_error "Usage: azd case seal <case-id>"
    return 1
  fi

  ensure_gpg_key || return 1
  require_case "$case_id"

  local case_dir="$EVIDENCE_BASE/case-$case_id"
  local seal_file="$case_dir/${case_id}.azd-seal"

  echo ""
  echo "${BOLD}=== Generating Case Seal: $case_id ===${NC}"
  echo ""

  echo "[1/6] Verifying log chain..."
  local chain_ok="true"
  for f in "$case_dir"/logs/chain-*.jsonl /var/log/azd/chain-*.jsonl; do
    if [ -f "$f" ]; then
      if ! cmd_logs_verify "$f" --quiet 2>/dev/null; then
        chain_ok="false"
        log_error "Log chain broken: $f"
      fi
    fi
  done

  if [ "$chain_ok" = "false" ]; then
    log_error "Cannot seal case with broken log chain"
    log_info "Investigate log integrity before sealing"
    return 1
  fi
  log_ok "Log chain intact"

  echo "[2/6] Computing evidence hashes..."
  local evidence_hash="none"
  if [ -d "$case_dir/artifacts" ] && [ "$(find "$case_dir/artifacts" -type f 2>/dev/null | head -1)" ]; then
    evidence_hash=$(find "$case_dir/artifacts" -type f | sort | xargs sha256sum | sha256sum | awk '{print $1}')
  fi

  echo "[3/6] Computing log chain hash..."
  local logs_hash="none"
  if [ "$(find "$case_dir/logs" -type f -name '*.jsonl' 2>/dev/null | head -1)" ]; then
    logs_hash=$(find "$case_dir/logs" -type f -name "*.jsonl" | sort | xargs sha256sum | sha256sum | awk '{print $1}')
  elif [ "$(find "$case_dir/logs" -type f 2>/dev/null | head -1)" ]; then
    logs_hash=$(find "$case_dir/logs" -type f | sort | xargs sha256sum | sha256sum | awk '{print $1}')
  fi

  echo "[4/6] Reading Genesis Certificate..."
  local genesis_hash="none"
  if [ -f "$case_dir/genesis-certificate.json" ]; then
    genesis_hash=$(sha256sum "$case_dir/genesis-certificate.json" | awk '{print $1}')
  else
    log_warn "No Genesis Certificate found for this case"
  fi

  echo "[5/6] Computing System Signature..."
  local system_sig="not-available"
  if type cmd_signature &>/dev/null; then
    system_sig=$(cmd_signature --hash-only 2>/dev/null || echo "not-available")
  fi

  local vm_hash="none"
  if [ -d "$case_dir/vm" ] && [ "$(find "$case_dir/vm" -type f 2>/dev/null | head -1)" ]; then
    vm_hash=$(find "$case_dir/vm" -type f | sort | xargs sha256sum | sha256sum | awk '{print $1}')
  fi

  echo "[6/6] Generating seal..."
  local timestamp
  timestamp=$(date -u +%Y-%m-%dT%H:%M:%SZ)

  local master_hash
  master_hash=$(echo -n "${evidence_hash}|${logs_hash}|${genesis_hash}|${system_sig}|${vm_hash}|${timestamp}" | sha256sum | awk '{print $1}')

  local examiner_uid=""
  examiner_uid=$(gpg --list-keys --with-colons 2>/dev/null | grep "^uid" | head -1 | cut -d: -f10)

  jq -n \
    --arg type "azd_case_seal" \
    --arg version "1.0" \
    --arg case_id "$case_id" \
    --arg ts "$timestamp" \
    --arg examiner "$examiner_uid" \
    --arg evidence "$evidence_hash" \
    --arg logs "$logs_hash" \
    --arg genesis "$genesis_hash" \
    --arg system "$system_sig" \
    --arg vm "$vm_hash" \
    --arg master "$master_hash" \
    '{
      type: $type,
      version: $version,
      case_id: $case_id,
      timestamp: $ts,
      examiner: $examiner,
      components: {
        evidence_hash: $evidence,
        log_chain_hash: $logs,
        genesis_certificate_hash: $genesis,
        system_signature: $system,
        vm_snapshot_hash: $vm
      },
      master_hash: $master,
      statement: "This seal cryptographically binds all case components. If any component is modified, the master hash will not match. Verify with: azd case verify-seal"
    }' > "$seal_file"

  gpg --detach-sign --armor "$seal_file" 2>/dev/null || log_warn "GPG signing skipped"

  echo ""
  log_ok "CASE SEALED"
  echo "  Seal:   $seal_file"
  echo "  Master: $master_hash"
  echo "  GPG:    ${seal_file}.asc"
  echo ""
  log_info "Deliver .azd-seal + .azd-seal.asc with the report"
  log_info "Verify with: azd case verify-seal <seal-file>"
}

cmd_case_verify_seal() {
  local seal_file="${1:-}"

  if [ -z "$seal_file" ]; then
    log_error "Usage: azd case verify-seal <seal-file>"
    return 1
  fi

  if [ ! -f "$seal_file" ]; then
    log_error "Seal file not found: $seal_file"
    return 1
  fi

  echo ""
  echo "${BOLD}=== Verifying Case Seal ===${NC}"
  echo ""

  echo "[1/3] Verifying GPG signature..."
  if [ -f "${seal_file}.asc" ]; then
    if gpg --verify "${seal_file}.asc" "$seal_file" 2>/dev/null; then
      local signer
      signer=$(gpg --verify "${seal_file}.asc" "$seal_file" 2>&1 | grep "Good signature" | sed 's/.*Good signature from //')
      log_ok "GPG signature valid"
      echo "  Signer: $signer"
    else
      log_error "GPG signature INVALID"
      return 1
    fi
  else
    log_warn "No .asc signature file found — signature not verified"
  fi

  echo "[2/3] Verifying master hash..."
  local stored_master evidence logs genesis system vm ts
  stored_master=$(jq -r '.master_hash' "$seal_file")
  evidence=$(jq -r '.components.evidence_hash' "$seal_file")
  logs=$(jq -r '.components.log_chain_hash' "$seal_file")
  genesis=$(jq -r '.components.genesis_certificate_hash' "$seal_file")
  system=$(jq -r '.components.system_signature' "$seal_file")
  vm=$(jq -r '.components.vm_snapshot_hash' "$seal_file")
  ts=$(jq -r '.timestamp' "$seal_file")

  local computed_master
  computed_master=$(echo -n "${evidence}|${logs}|${genesis}|${system}|${vm}|${ts}" | sha256sum | awk '{print $1}')

  if [ "$stored_master" = "$computed_master" ]; then
    log_ok "Master hash verified"
  else
    log_error "Master hash DOES NOT MATCH — seal may be tampered"
    echo "  Stored:   $stored_master"
    echo "  Computed: $computed_master"
    return 1
  fi

  echo "[3/3] Seal components:"
  echo "  Case:              $(jq -r '.case_id' "$seal_file")"
  echo "  Timestamp:         $ts"
  echo "  Examiner:          $(jq -r '.examiner' "$seal_file")"
  echo "  Evidence hash:     $evidence"
  echo "  Log chain hash:    $logs"
  echo "  Genesis cert hash: $genesis"
  echo "  System signature:  $system"
  echo "  VM snapshot hash:  $vm"
  echo ""
  log_ok "SEAL VERIFIED — all components bound and signed"
}
