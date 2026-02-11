# case.sh — case management

cmd_case() {
  local action="${1:-}"
  shift || true

  case "$action" in
    create)      case_create "$@" ;;
    list)        case_list ;;
    close)       case_close "$@" ;;
    seal)        cmd_case_seal "$@" ;;
    verify-seal) cmd_case_verify_seal "$@" ;;
    status)      case_status "$@" ;;
    *)
      echo "Usage: azd case {create|list|close|seal|verify-seal|status}"
      echo ""
      echo "  create      --id CASE_ID [--type TYPE]   Create a new case"
      echo "  list                                      List all cases"
      echo "  close       --id CASE_ID [--export FMT]  Close and seal a case"
      echo "  seal        CASE_ID                       Generate cryptographic case seal"
      echo "  verify-seal SEAL_FILE                     Verify a case seal"
      echo "  status      --id CASE_ID                  Show case details"
      ;;
  esac
}

case_create() {
  local case_id=""
  local case_type="general"

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --id)   case_id="$2"; shift 2 ;;
      --type) case_type="$2"; shift 2 ;;
      *)      log_error "Unknown option: $1"; return 1 ;;
    esac
  done

  if [ -z "$case_id" ]; then
    log_error "Case ID required: azd case create --id YYYY-NNN"
    return 1
  fi

  local case_dir="$EVIDENCE_BASE/case-$case_id"

  if [ -d "$case_dir" ]; then
    log_error "Case $case_id already exists at $case_dir"
    return 1
  fi

  log_info "Creating case $case_id (type: $case_type)..."

  mkdir -p "$case_dir"/{artifacts,logs,reports,vm,timeline}

  cat > "$case_dir/.metadata.json" <<EOF
{
  "case_id": "$case_id",
  "type": "$case_type",
  "created": "$(ts)",
  "created_by": "$(whoami)",
  "hostname": "$(hostname)",
  "system_hash": "$(nixos-version --hash 2>/dev/null || echo 'unknown')",
  "status": "open"
}
EOF

  # Initialize chain of custody
  azd-custody init "$case_id" 2>/dev/null || true

  # Case log (append-only)
  echo "$(ts) CASE_CREATED id=$case_id type=$case_type user=$(whoami)" \
    > "$case_dir/logs/case.log"
  chattr +a "$case_dir/logs/case.log" 2>/dev/null || true

  log_ok "Case $case_id created at $case_dir"
}

case_list() {
  echo ""
  printf "  ${BOLD}%-15s %-15s %-10s %s${NC}\n" "CASE ID" "TYPE" "STATUS" "CREATED"
  echo "  ─────────────────────────────────────────────────────────"

  for case_dir in "$EVIDENCE_BASE"/case-*/; do
    if [ -d "$case_dir" ]; then
      local meta="$case_dir/.metadata.json"
      if [ -f "$meta" ]; then
        printf "  %-15s %-15s %-10s %s\n" \
          "$(jq -r '.case_id' "$meta")" \
          "$(jq -r '.type' "$meta")" \
          "$(jq -r '.status' "$meta")" \
          "$(jq -r '.created' "$meta")"
      fi
    fi
  done
  echo ""
}

case_close() {
  local case_id=""
  local export_format="e01"

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --id)     case_id="$2"; shift 2 ;;
      --export) export_format="$2"; shift 2 ;;
      *)        log_error "Unknown option: $1"; return 1 ;;
    esac
  done

  if [ -z "$case_id" ]; then
    log_error "Case ID required"; return 1
  fi

  local case_dir="$EVIDENCE_BASE/case-$case_id"
  require_case "$case_id"

  log_info "Closing case $case_id..."

  # Final hash of entire case directory
  local final_hash
  final_hash=$(find "$case_dir" -type f -not -name ".final-hash*" \
    | sort | xargs sha256sum | sha256sum | cut -d' ' -f1)

  echo "$final_hash" > "$case_dir/.final-hash"

  # Sign
  gpg --armor --detach-sign "$case_dir/.final-hash" 2>/dev/null || \
    log_warn "GPG signing failed — ensure GPG key is configured"

  # Update metadata
  local tmp
  tmp=$(mktemp)
  jq '.status = "closed" | .closed = "'"$(ts)"'" | .final_hash = "'"$final_hash"'"' \
    "$case_dir/.metadata.json" > "$tmp" && mv "$tmp" "$case_dir/.metadata.json"

  echo "$(ts) CASE_CLOSED id=$case_id final_hash=$final_hash user=$(whoami)" \
    >> "$case_dir/logs/case.log"

  azd-custody seal "$case_id" 2>/dev/null || true

  log_ok "Case $case_id closed"
  log_ok "Final hash: $final_hash"
}

case_status() {
  local case_id=""
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --id) case_id="$2"; shift 2 ;;
      *)    shift ;;
    esac
  done

  require_case "$case_id"
  local case_dir="$EVIDENCE_BASE/case-$case_id"

  echo ""
  jq . "$case_dir/.metadata.json"
  echo ""
  log_info "Artifacts: $(find "$case_dir/artifacts" -type f 2>/dev/null | wc -l) files"
  log_info "Disk usage: $(du -sh "$case_dir" 2>/dev/null | cut -f1)"
  echo ""
}
