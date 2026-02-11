# verify.sh — evidence verification

cmd_verify() {
  local evidence_file=""
  local expected_hash=""
  local case_id=""

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --evidence) evidence_file="$2"; shift 2 ;;
      --hash)     expected_hash="$2"; shift 2 ;;
      --case)     case_id="$2"; shift 2 ;;
      *)          log_error "Unknown option: $1"; return 1 ;;
    esac
  done

  if [ -z "$evidence_file" ]; then
    echo "Usage: azd verify --evidence FILE [--hash EXPECTED_HASH] [--case CASE_ID]"
    echo ""
    echo "Verify the integrity of evidence files."
    echo "Checks SHA-256 hash and GPG signature if available."
    return 1
  fi

  if [ ! -f "$evidence_file" ]; then
    log_error "File not found: $evidence_file"
    return 1
  fi

  echo ""
  log_info "Verifying: $evidence_file"
  echo "─────────────────────────────────────"

  # Compute hash
  local actual_hash
  actual_hash=$(sha256sum "$evidence_file" | cut -d' ' -f1)
  echo -e "SHA-256:    $actual_hash"

  # Compare if expected hash provided
  if [ -n "$expected_hash" ]; then
    if [ "$actual_hash" = "$expected_hash" ]; then
      echo -e "Match:      ${GREEN}PASS${NC} — hash matches expected value"
    else
      echo -e "Match:      ${RED}FAIL${NC} — hash does NOT match"
      echo -e "Expected:   $expected_hash"
      return 1
    fi
  fi

  # Check for sidecar hash file
  for ext in sha256 sha512; do
    if [ -f "${evidence_file}.${ext}" ]; then
      echo -e "Sidecar:    ${evidence_file}.${ext} found"
    fi
  done

  # Check GPG signature
  if [ -f "${evidence_file}.sig" ]; then
    echo ""
    log_info "GPG Signature:"
    if gpg --verify "${evidence_file}.sig" "$evidence_file" 2>&1; then
      echo -e "Signature:  ${GREEN}VALID${NC}"
    else
      echo -e "Signature:  ${RED}INVALID${NC}"
    fi
  else
    echo -e "Signature:  ${YELLOW}no .sig file found${NC}"
  fi

  # Log the verification if case provided
  if [ -n "$case_id" ]; then
    local case_dir="$EVIDENCE_BASE/case-$case_id"
    if [ -d "$case_dir" ]; then
      echo "$(ts) VERIFY file=$evidence_file hash=$actual_hash user=$(whoami)" \
        >> "$case_dir/logs/case.log"
    fi
  fi

  echo ""
}

cmd_verify_e01() {
  local e01_file="${1:-}"
  local expected_hash="${2:-}"
  local case_id="${3:-}"

  if [ -z "$e01_file" ]; then
    echo "Usage: azd verify-e01 <file.E01> [expected-hash] [--case CASE_ID]"
    echo ""
    echo "Verify an EnCase E01 forensic image independently."
    echo "Requires libewf tools (ewfverify, ewfinfo)."
    return 1
  fi

  if [ ! -f "$e01_file" ]; then
    log_error "File not found: $e01_file"
    return 1
  fi

  echo ""
  echo "${BOLD}=== E01 Independent Verification ===${NC}"
  echo "File: $e01_file"
  echo "─────────────────────────────────────"

  if ! command -v ewfverify &>/dev/null; then
    log_error "ewfverify not found. libewf tools required."
    log_info "On Azdart: tools are included when azd.tools.disk.enable = true"
    return 1
  fi

  echo ""
  echo "[1/4] Verifying E01 container integrity..."
  local verify_result
  if ewfverify "$e01_file" 2>&1; then
    log_ok "E01 container integrity verified"
  else
    log_error "E01 container verification FAILED"
  fi

  echo ""
  echo "[2/4] Extracting E01 metadata..."
  if command -v ewfinfo &>/dev/null; then
    ewfinfo "$e01_file" 2>/dev/null | grep -iE "md5|sha|hash|case|description|examiner|notes"
  fi

  echo ""
  echo "[3/4] Computing independent hash of raw data..."
  if [ -n "$expected_hash" ]; then
    local actual_hash=""
    if command -v ewfexport &>/dev/null; then
      actual_hash=$(ewfexport -t - "$e01_file" 2>/dev/null | sha256sum | awk '{print $1}')
    fi

    if [ -n "$actual_hash" ]; then
      echo "SHA-256 (raw data): $actual_hash"
      if [ "$actual_hash" = "$expected_hash" ]; then
        printf "Match: %b\n" "${GREEN}PASS${NC} — hash matches expected value"
      else
        printf "Match: %b\n" "${RED}FAIL${NC} — hash does NOT match"
        echo "Expected: $expected_hash"
        echo "Got:      $actual_hash"
      fi
    else
      log_warn "Could not compute raw data hash (ewfexport may not support pipe mode)"
    fi
  else
    log_info "No expected hash provided. Skipping comparison."
    log_info "Provide hash as second argument for full verification."
  fi

  echo ""
  echo "[4/4] File details..."
  echo "Size: $(du -h "$e01_file" | cut -f1)"
  echo "File SHA-256: $(sha256sum "$e01_file" | awk '{print $1}')"

  if [ -n "$case_id" ]; then
    local case_dir="$EVIDENCE_BASE/case-$case_id"
    if [ -d "$case_dir" ]; then
      echo "$(ts) VERIFY_E01 file=$e01_file user=$(whoami)" \
        >> "$case_dir/logs/case.log"
      azd-custody access "$case_id" "verify-e01:$e01_file" 2>/dev/null || true
    fi
  fi

  echo ""
}

cmd_verify_raw() {
  local raw_file="${1:-}"
  local expected_hash="${2:-}"

  if [ -z "$raw_file" ]; then
    echo "Usage: azd verify-raw <file.dd|file.raw|file.img> [expected-hash]"
    echo ""
    echo "Verify a raw/dd forensic image."
    return 1
  fi

  if [ ! -f "$raw_file" ]; then
    log_error "File not found: $raw_file"
    return 1
  fi

  echo ""
  echo "${BOLD}=== Raw Image Verification ===${NC}"
  echo "File: $raw_file"
  echo "─────────────────────────────────────"

  echo ""
  echo "[1/2] Computing SHA-256..."
  local actual_hash
  actual_hash=$(sha256sum "$raw_file" | awk '{print $1}')
  echo "SHA-256: $actual_hash"

  if [ -n "$expected_hash" ]; then
    echo ""
    echo "[2/2] Comparing with expected hash..."
    if [ "$actual_hash" = "$expected_hash" ]; then
      printf "Match: %b\n" "${GREEN}PASS${NC}"
    else
      printf "Match: %b\n" "${RED}FAIL${NC}"
      echo "Expected: $expected_hash"
    fi
  else
    echo ""
    echo "[2/2] No expected hash provided. Record this hash for future verification."
  fi

  echo ""
}
