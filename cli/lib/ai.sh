# ai.sh — local AI forensic assistant (triage only, NOT evidence)

ai_disclaimer() {
  echo ""
  echo "${YELLOW}${BOLD}+------------------------------------------------------+${NC}"
  echo "${YELLOW}${BOLD}|  AI RESULT — triage/assistance only, NOT evidence.   |${NC}"
  echo "${YELLOW}${BOLD}|  Do not include as primary proof in forensic reports. |${NC}"
  echo "${YELLOW}${BOLD}|  All findings must be verified with deterministic     |${NC}"
  echo "${YELLOW}${BOLD}|  tools before inclusion in expert testimony.          |${NC}"
  echo "${YELLOW}${BOLD}+------------------------------------------------------+${NC}"
  echo ""
}

cmd_ai() {
  local action="${1:-}"
  shift || true

  case "$action" in
    analyze)  ai_analyze "$@" ;;
    ask)      ai_ask "$@" ;;
    report)   ai_report "$@" ;;
    download) ai_download "$@" ;;
    *)
      echo "Usage: azd ai {analyze|ask|report|download}"
      echo ""
      echo "  analyze  FILE              Analyze a file with local AI"
      echo "  ask      \"QUESTION\"        Ask the forensic AI assistant"
      echo "  report   --case CASE_ID    Generate case report draft"
      echo "  download MODEL_NAME        Download an AI model"
      ;;
  esac
}

ai_analyze() {
  local file="${1:-}"
  local case_id="${2:-}"

  if [ -z "$file" ] || [ ! -f "$file" ]; then
    log_error "Usage: azd ai analyze <file> [case-id]"
    return 1
  fi

  ai_disclaimer

  local file_type file_hash file_size yara_results=""
  file_type=$(file -b "$file")
  file_hash=$(sha256sum "$file" | cut -d' ' -f1)
  file_size=$(stat -c%s "$file" 2>/dev/null || stat -f%z "$file" 2>/dev/null)

  log_info "[1/3] Running deterministic tools..."
  if command -v yara &>/dev/null; then
    if [ -d /etc/azdart/rules ] && ls /etc/azdart/rules/*.yar &>/dev/null; then
      yara_results=$(yara -r /etc/azdart/rules/*.yar "$file" 2>/dev/null || echo "no matches")
    else
      yara_results="no YARA rules installed"
    fi
  else
    yara_results="yara not available"
  fi

  log_info "[2/3] Computing hashes..."
  echo "  SHA-256: $file_hash"
  echo "  Type:    $file_type"
  echo "  Size:    $file_size bytes"
  echo "  YARA:    $yara_results"

  log_info "[3/3] Querying AI for correlation..."
  local ai_response=""
  local prompt="You are a digital forensic analyst. Analyze this file based ONLY on the provided data.
File: $(basename "$file")
Type: $file_type
SHA256: $file_hash
Size: $file_size bytes
YARA results: $yara_results

Respond ONLY with findings you can link to the data above.
For each finding, cite the specific evidence (hash, YARA rule, file type, size).
If you cannot link a finding to specific data, mark it as UNVERIFIED SUGGESTION."

  ai_response=$(echo "$prompt" | ollama run codellama:13b 2>/dev/null || \
    echo "$prompt" | ollama run mistral:7b 2>/dev/null || \
    echo "AI_UNAVAILABLE")

  if [ "$ai_response" = "AI_UNAVAILABLE" ]; then
    log_error "Ollama not available. Run: azd ai download mistral:7b"
    return 1
  fi

  echo ""
  echo "${BOLD}--- AI Triage Result ---${NC}"
  echo "$ai_response"

  local timestamp
  timestamp=$(date -u +%Y-%m-%dT%H:%M:%SZ)
  local report_file=""

  if [ -n "$case_id" ] && [ -d "$EVIDENCE_BASE/case-$case_id" ]; then
    report_file="$EVIDENCE_BASE/case-$case_id/ai-triage-$(date +%s).json"
  else
    report_file="/tmp/azd-ai-triage-$(date +%s).json"
  fi

  jq -n \
    --arg type "ai_triage" \
    --arg disclaimer "AI triage result — not primary evidence" \
    --arg ts "$timestamp" \
    --arg target "$file" \
    --arg target_hash "$file_hash" \
    --arg file_type "$file_type" \
    --arg file_size "$file_size" \
    --arg yara "$yara_results" \
    --arg ai_response "$ai_response" \
    '{
      type: $type,
      disclaimer: $disclaimer,
      timestamp: $ts,
      target: $target,
      deterministic_evidence: {
        sha256: $target_hash,
        file_type: $file_type,
        file_size: $file_size,
        yara_matches: $yara
      },
      ai_suggestion: $ai_response,
      verification: "Manually validate each finding before including in report"
    }' > "$report_file"

  echo ""
  log_ok "Triage report saved: $report_file"
  log_warn "AI findings require manual verification with deterministic tools."
}

ai_ask() {
  local question="$*"

  if [ -z "$question" ]; then
    log_error "Usage: azd ai ask \"your question\""
    return 1
  fi

  ai_disclaimer
  echo "You are a digital forensic expert. Answer concisely: $question" \
    | ollama run mistral:7b 2>/dev/null || \
    log_error "Ollama not available. Run: azd ai download mistral:7b"
}

ai_report() {
  local case_id=""
  local template="standard"

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --case)     case_id="$2"; shift 2 ;;
      --template) template="$2"; shift 2 ;;
      *)          shift ;;
    esac
  done

  if [ -z "$case_id" ]; then
    log_error "Usage: azd ai report --case CASE_ID [--template NAME]"
    return 1
  fi

  require_case "$case_id"
  local case_dir="$EVIDENCE_BASE/case-$case_id"

  ai_disclaimer
  log_info "Generating report draft for case $case_id..."

  local meta
  meta=$(cat "$case_dir/.metadata.json")
  local artifacts
  artifacts=$(find "$case_dir/artifacts" -type f -exec basename {} \; 2>/dev/null | head -20)

  local prompt="Generate a forensic report draft for:
Case: $case_id
Metadata: $meta
Artifacts found: $artifacts
Template: $template

Structure: Executive Summary, Methodology, Findings, Timeline, Conclusions, Recommendations."

  echo "$prompt" | ollama run mistral:7b 2>/dev/null || \
    log_error "Ollama not available"
}

ai_download() {
  local model="${1:-}"

  if [ -z "$model" ]; then
    echo "Available models:"
    echo "  codellama:13b   Code and malware analysis"
    echo "  mistral:7b      General forensic assistant"
    echo ""
    echo "Usage: azd ai download <model>"
    return
  fi

  log_info "Downloading model $model..."
  ollama pull "$model"
  log_ok "Model $model ready"
}
