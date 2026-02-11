# gpg-guard.sh — GPG key detection and guided creation

ensure_gpg_key() {
  if gpg --list-secret-keys --with-colons 2>/dev/null | grep -q "^sec:"; then
    return 0
  fi

  echo ""
  echo "${CYAN}${BOLD}+------------------------------------------------------+${NC}"
  echo "${CYAN}${BOLD}|  No examiner GPG key found.                          |${NC}"
  echo "${CYAN}${BOLD}|  A GPG key is required to sign evidence and logs.    |${NC}"
  echo "${CYAN}${BOLD}|  Setting up your examiner identity now.              |${NC}"
  echo "${CYAN}${BOLD}+------------------------------------------------------+${NC}"
  echo ""

  local examiner_name examiner_email examiner_org
  read -p "Full name (as it appears in reports): " examiner_name
  read -p "Email: " examiner_email
  read -p "Organization (optional, press Enter to skip): " examiner_org

  if [ -z "$examiner_name" ] || [ -z "$examiner_email" ]; then
    log_error "Name and email are required."
    return 1
  fi

  local comment="${examiner_org:-Azdart Forensic Examiner}"

  echo ""
  log_info "Generating 4096-bit RSA key for: $examiner_name ($comment) <$examiner_email>"
  log_info "This may take a moment..."

  gpg --batch --gen-key <<EOF
%no-protection
Key-Type: RSA
Key-Length: 4096
Subkey-Type: RSA
Subkey-Length: 4096
Name-Real: $examiner_name
Name-Comment: $comment
Name-Email: $examiner_email
Expire-Date: 2y
%commit
EOF

  if [ $? -ne 0 ]; then
    log_error "Key generation failed."
    log_info "Run 'azd setup gpg' manually for troubleshooting."
    return 1
  fi

  local key_id
  key_id=$(gpg --list-keys --with-colons "$examiner_email" 2>/dev/null | grep "^pub:" | head -1 | cut -d: -f5)

  echo ""
  log_ok "GPG key created successfully"
  echo "  Key ID:  $key_id"
  echo "  Expires: $(date -d '+2 years' +%Y-%m-%d 2>/dev/null || echo '2 years from now')"
  echo ""
  log_warn "IMPORTANT: Back up your key securely."
  echo "  Export: gpg --export-secret-keys $examiner_email > examiner-key-backup.gpg"
  echo ""

  local pubkey_dir="/home/azd/.gnupg"
  mkdir -p "$pubkey_dir" 2>/dev/null || pubkey_dir="/tmp"
  gpg --export --armor "$examiner_email" > "$pubkey_dir/examiner-public.asc"
  log_ok "Public key saved to $pubkey_dir/examiner-public.asc"
  log_info "Include this in case deliverables for signature verification."

  return 0
}
