# genesis.sh — system identity verification certificate

cmd_genesis() {
  local case_id="${1:-}"

  if [ -z "$case_id" ]; then
    log_error "Usage: azd genesis <case-id>"
    return 1
  fi

  ensure_gpg_key || return 1

  echo ""
  echo "${BOLD}=== Azdart Genesis Certificate ===${NC}"
  echo ""

  echo "[1/4] Computing system state..."
  local system_path="not-available"
  local system_hash="not-available"
  local flake_hash="not-available"
  local nixos_ver="not-available"

  if command -v nixos-version &>/dev/null; then
    nixos_ver=$(nixos-version 2>/dev/null || echo "unknown")
  fi

  if [ -L /run/current-system ]; then
    system_path=$(readlink -f /run/current-system)
    if command -v nix-store &>/dev/null; then
      system_hash=$(nix-store --query --hash "$system_path" 2>/dev/null || echo "query-failed")
    fi
  fi

  if [ -f /etc/nixos/flake.lock ]; then
    flake_hash=$(sha256sum /etc/nixos/flake.lock | awk '{print $1}')
  elif [ -f ./flake.lock ]; then
    flake_hash=$(sha256sum ./flake.lock | awk '{print $1}')
  fi

  echo "[2/4] Fetching official manifest..."
  local official_hash=""
  local manifest_url="https://raw.githubusercontent.com/quaixar-tech/azdart/main/manifests/v${AZDART_VERSION}.sha256"

  if command -v curl &>/dev/null; then
    official_hash=$(curl -sf "$manifest_url" 2>/dev/null | grep "system:" | awk '{print $2}' || echo "")
  fi

  if [ -z "$official_hash" ] && [ -f /etc/azdart/manifests/current.sha256 ]; then
    official_hash=$(grep "system:" /etc/azdart/manifests/current.sha256 | awk '{print $2}')
  fi

  echo "[3/4] Verifying integrity..."
  local match="unknown"
  if [ -n "$official_hash" ] && [ "$official_hash" != "" ]; then
    if [ "$system_hash" = "$official_hash" ]; then
      match="true"
      log_ok "System matches official Azdart release"
    else
      match="false"
      log_warn "System does NOT match official release"
      log_info "This may indicate modifications. Document in report."
    fi
  else
    log_warn "Could not fetch official manifest — local verification only"
  fi

  echo "[4/4] Verifying nix store..."
  local store_ok="true"
  if command -v nix-store &>/dev/null; then
    local store_verify
    store_verify=$(nix-store --verify --check-contents 2>&1 | tail -1 || echo "ok")
    if echo "$store_verify" | grep -qi "error\|corrupt"; then
      store_ok="false"
    fi
  fi

  local case_dir="$EVIDENCE_BASE/case-$case_id"
  local cert_file="$case_dir/genesis-certificate.json"
  local timestamp
  timestamp=$(date -u +%Y-%m-%dT%H:%M:%SZ)

  mkdir -p "$case_dir" 2>/dev/null || true

  jq -n \
    --arg type "genesis_certificate" \
    --arg ts "$timestamp" \
    --arg nixos_ver "$nixos_ver" \
    --arg sys_path "$system_path" \
    --arg sys_hash "$system_hash" \
    --arg flake_hash "$flake_hash" \
    --arg store_ok "$store_ok" \
    --arg official "$official_hash" \
    --arg match "$match" \
    '{
      type: $type,
      timestamp: $ts,
      system: {
        nixos_version: $nixos_ver,
        system_path: $sys_path,
        system_hash: $sys_hash,
        flake_lock_hash: $flake_hash,
        nix_store_integrity: $store_ok
      },
      verification: {
        official_manifest_hash: $official,
        matches_official: $match
      },
      statement: "This certificate attests the state of the analysis environment BEFORE any evidence was processed."
    }' > "$cert_file"

  gpg --detach-sign --armor "$cert_file" 2>/dev/null || log_warn "GPG signing skipped"

  echo ""
  log_ok "Genesis Certificate generated: $cert_file"
  log_ok "Attached to case $case_id"
}
