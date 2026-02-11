# session.sh — session player (analysis black box replay)

cmd_session() {
  local action="${1:-}"
  shift || true

  case "$action" in
    replay) cmd_session_replay "$@" ;;
    status) cmd_session_status ;;
    *)
      echo "Usage: azd session {replay|status}"
      echo ""
      echo "  replay [--case ID] [--date YYYYMMDD]   Replay session timeline"
      echo "  status                                  Show current recording status"
      ;;
  esac
}

cmd_session_replay() {
  local case_id=""
  local date_str=""

  while [[ $# -gt 0 ]]; do
    case "$1" in
      --case) case_id="$2"; shift 2 ;;
      --date) date_str="$2"; shift 2 ;;
      *)      log_error "Unknown option: $1"; return 1 ;;
    esac
  done

  if [ -n "$case_id" ]; then
    local case_dir="$EVIDENCE_BASE/case-$case_id"
    require_case "$case_id"

    echo "${BOLD}=== Session Replay: Case $case_id ===${NC}"
    echo ""

    local found=0
    for f in "$case_dir"/logs/session-*.jsonl /var/log/azd/session-*.jsonl; do
      if [ -f "$f" ]; then
        found=1
        local fname
        fname=$(basename "$f")
        local day="${fname#session-}"
        day="${day%.jsonl}"

        echo "${BOLD}--- $day ---${NC}"
        jq -r '"[\(.timestamp)] \(.user)@\(.cwd) $ \(.command)  [exit:\(.exit_code)]"' "$f" 2>/dev/null || \
        jq -r '"[\(.timestamp)] \(.user)@\(.cwd) $ \(.command)"' "$f"
        echo ""
      fi
    done

    if [ $found -eq 0 ]; then
      log_warn "No session logs found for case $case_id"
    fi
    return
  fi

  if [ -z "$date_str" ]; then
    date_str=$(date +%Y%m%d)
  fi

  local log_file="/var/log/azd/session-${date_str}.jsonl"

  if [ ! -f "$log_file" ]; then
    log_error "No session log for date: $date_str"
    log_info "Available sessions:"
    ls /var/log/azd/session-*.jsonl 2>/dev/null | while read -r f; do
      local d
      d=$(basename "$f")
      d="${d#session-}"
      d="${d%.jsonl}"
      echo "  $d"
    done
    return 1
  fi

  echo "${BOLD}=== Session Replay: $date_str ===${NC}"
  echo ""

  local sig_status="${YELLOW}unsigned${NC}"
  if [ -f "${log_file}.sig" ] || [ -f "${log_file}.asc" ]; then
    sig_status="${GREEN}signed${NC}"
  fi
  printf "Signature: %b\n" "$sig_status"
  echo ""

  jq -r '"[\(.timestamp)] \(.user)@\(.cwd) $ \(.command)  [exit:\(.exit_code)]"' "$log_file" 2>/dev/null || \
  jq -r '"[\(.timestamp)] \(.user)@\(.cwd) $ \(.command)"' "$log_file"

  echo ""
  echo "Total commands: $(wc -l < "$log_file")"
}

cmd_session_status() {
  echo "${BOLD}=== Session Recording Status ===${NC}"
  echo ""

  if [ -f /etc/profile.d/azd-session.sh ]; then
    log_ok "Session recording: ACTIVE"
  else
    log_warn "Session recording: INACTIVE"
    log_info "Enable with azd.audit.sessionPlayer.enable = true"
  fi

  local today
  today=$(date +%Y%m%d)
  local today_log="/var/log/azd/session-${today}.jsonl"

  if [ -f "$today_log" ]; then
    echo "Today's log:     $today_log"
    echo "Commands today:  $(wc -l < "$today_log")"
  else
    echo "Today's log:     (none yet)"
  fi

  echo ""
  echo "All session logs:"
  local total=0
  for f in /var/log/azd/session-*.jsonl; do
    if [ -f "$f" ]; then
      local count
      count=$(wc -l < "$f")
      total=$((total + count))
      local d
      d=$(basename "$f")
      d="${d#session-}"
      d="${d%.jsonl}"
      local signed=""
      if [ -f "${f}.sig" ] || [ -f "${f}.asc" ]; then
        signed=" [signed]"
      fi
      echo "  $d: $count commands${signed}"
    fi
  done
  echo ""
  echo "Total recorded:  $total commands"
}
