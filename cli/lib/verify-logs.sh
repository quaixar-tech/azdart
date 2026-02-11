# verify-logs.sh — hash-chained log verification

cmd_logs() {
  local action="${1:-}"
  shift || true

  case "$action" in
    verify) cmd_logs_verify "$@" ;;
    show)   cmd_logs_show "$@" ;;
    *)
      echo "Usage: azd logs {verify|show}"
      echo ""
      echo "  verify [FILE]   Verify hash chain integrity of a log file"
      echo "  show   [DATE]   Show today's (or DATE's) chained log entries"
      ;;
  esac
}

cmd_logs_verify() {
  local log_file="${1:-/var/log/azd/chain-$(date +%Y%m%d).jsonl}"
  local quiet=false

  if [ "${1:-}" = "--quiet" ] || [ "${2:-}" = "--quiet" ]; then
    quiet=true
  fi

  if [ ! -f "$log_file" ]; then
    if [ "$quiet" = false ]; then
      log_error "Log file not found: $log_file"
    fi
    return 1
  fi

  local errors=0
  local total=0
  local prev_hash=""

  if [ "$quiet" = false ]; then
    echo "${BOLD}=== Verifying log chain: $log_file ===${NC}"
    echo ""
  fi

  while IFS= read -r line; do
    total=$((total + 1))
    local entry_prev entry_hash entry_ts entry_data

    entry_prev=$(echo "$line" | jq -r '.prev_hash')
    entry_hash=$(echo "$line" | jq -r '.hash')
    entry_ts=$(echo "$line" | jq -r '.timestamp')
    entry_data=$(echo "$line" | jq -r '.data')

    if [ -n "$prev_hash" ] && [ "$entry_prev" != "$prev_hash" ]; then
      if [ "$quiet" = false ]; then
        log_error "CHAIN BROKEN at entry $total (timestamp: $entry_ts)"
        echo "  Expected prev_hash: $prev_hash"
        echo "  Got prev_hash:      $entry_prev"
      fi
      errors=$((errors + 1))
    fi

    local expected_hash
    expected_hash=$(echo -n "$entry_ts|$entry_data|$entry_prev" | sha256sum | awk '{print $1}')
    if [ "$entry_hash" != "$expected_hash" ]; then
      if [ "$quiet" = false ]; then
        log_error "HASH MISMATCH at entry $total (timestamp: $entry_ts)"
        echo "  Expected: $expected_hash"
        echo "  Got:      $entry_hash"
      fi
      errors=$((errors + 1))
    fi

    prev_hash="$entry_hash"
  done < "$log_file"

  if [ "$quiet" = false ]; then
    echo ""
    if [ $errors -eq 0 ]; then
      log_ok "CHAIN VERIFIED: $total entries, no breaks detected"
    else
      log_error "CHAIN COMPROMISED: $errors errors in $total entries"
      echo "  Log integrity cannot be guaranteed"
    fi
  fi

  [ $errors -eq 0 ]
}

cmd_logs_show() {
  local date_str="${1:-$(date +%Y%m%d)}"
  local log_file="/var/log/azd/chain-${date_str}.jsonl"

  if [ ! -f "$log_file" ]; then
    log_error "No log file for date: $date_str"
    log_info "Available logs:"
    ls /var/log/azd/chain-*.jsonl 2>/dev/null || echo "  (none)"
    return 1
  fi

  echo "${BOLD}=== Chained Log: $date_str ===${NC}"
  echo ""
  jq -r '"[\(.timestamp)] \(.data)"' "$log_file"
  echo ""
  echo "Total entries: $(wc -l < "$log_file")"
}
