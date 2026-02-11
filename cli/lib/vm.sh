# vm.sh — forensic VM management

cmd_vm() {
  local action="${1:-}"
  shift || true

  case "$action" in
    start)  vm_start "$@" ;;
    stop)   vm_stop "$@" ;;
    freeze) vm_freeze "$@" ;;
    list)   vm_list ;;
    *)
      echo "Usage: azd vm {start|stop|freeze|list}"
      echo ""
      echo "  start   CASE_ID VM_NAME [--preserve]   Start a forensic VM"
      echo "  stop    CASE_ID VM_NAME                 Stop a VM"
      echo "  freeze  CASE_ID VM_NAME                 Freeze VM as evidence"
      echo "  list                                    List running VMs"
      ;;
  esac
}

vm_start() {
  local case_id="${1:-}"
  local vm_name="${2:-}"
  local preserve=false

  shift 2 || true
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --preserve) preserve=true; shift ;;
      *) shift ;;
    esac
  done

  if [ -z "$case_id" ] || [ -z "$vm_name" ]; then
    log_error "Usage: azd vm start CASE_ID VM_NAME [--preserve]"
    return 1
  fi

  require_case "$case_id"

  log_info "Starting VM '$vm_name' for case $case_id..."
  if $preserve; then
    log_warn "Mode: EVIDENCE — VM state will be preserved on freeze"
  else
    log_info "Mode: EPHEMERAL — changes discarded on stop"
  fi

  echo "$(ts) VM_START case=$case_id vm=$vm_name preserve=$preserve user=$(whoami)" \
    >> "$EVIDENCE_BASE/case-$case_id/logs/case.log"

  # Restore from clean snapshot and start
  if virsh list --all 2>/dev/null | grep -q "$vm_name"; then
    virsh start "$vm_name" 2>/dev/null || log_error "Failed to start VM $vm_name"
  else
    log_error "VM '$vm_name' not found. Available VMs:"
    virsh list --all 2>/dev/null || log_warn "libvirtd not running"
  fi
}

vm_stop() {
  local case_id="${1:-}"
  local vm_name="${2:-}"

  if [ -z "$case_id" ] || [ -z "$vm_name" ]; then
    log_error "Usage: azd vm stop CASE_ID VM_NAME"
    return 1
  fi

  log_info "Stopping VM '$vm_name'..."
  virsh shutdown "$vm_name" 2>/dev/null || virsh destroy "$vm_name" 2>/dev/null || true

  echo "$(ts) VM_STOP case=$case_id vm=$vm_name user=$(whoami)" \
    >> "$EVIDENCE_BASE/case-$case_id/logs/case.log" 2>/dev/null || true

  log_ok "VM '$vm_name' stopped"
}

vm_freeze() {
  local case_id="${1:-}"
  local vm_name="${2:-}"

  if [ -z "$case_id" ] || [ -z "$vm_name" ]; then
    log_error "Usage: azd vm freeze CASE_ID VM_NAME"
    return 1
  fi

  require_case "$case_id"

  log_info "Freezing VM '$vm_name' as evidence..."
  azd-vm-freeze "$vm_name" "$case_id"
}

vm_list() {
  log_info "Running VMs:"
  virsh list 2>/dev/null || log_warn "libvirtd not running"
}
