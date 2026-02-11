{ config, lib, pkgs, ... }:

with lib;

let
  cfg = config.azd.vms;

  vm-freeze = pkgs.writeShellScriptBin "azd-vm-freeze" ''
    set -euo pipefail

    VM_NAME="$1"
    CASE_ID="$2"
    EVIDENCE_DIR="/evidence/case-$CASE_ID/vm"

    mkdir -p "$EVIDENCE_DIR"

    echo "[*] Suspending VM $VM_NAME..."
    virsh suspend "$VM_NAME"

    echo "[*] Saving VM state (memory + disk)..."
    virsh save "$VM_NAME" "$EVIDENCE_DIR/$VM_NAME.state"

    echo "[*] Copying disk image..."
    VM_DISK=$(virsh domblklist "$VM_NAME" | awk 'NR==3{print $2}')
    cp "$VM_DISK" "$EVIDENCE_DIR/$VM_NAME.qcow2"

    echo "[*] Computing hashes..."
    sha256sum "$EVIDENCE_DIR"/* > "$EVIDENCE_DIR/checksums.sha256"

    echo "[*] Signing..."
    gpg --armor --detach-sign "$EVIDENCE_DIR/checksums.sha256" 2>/dev/null || true

    echo "[*] Recording in chain of custody..."
    echo "$(date -u +%Y-%m-%dT%H:%M:%SZ) VM_FROZEN vm=$VM_NAME case=$CASE_ID" \
      >> "/evidence/case-$CASE_ID/logs/case.log"

    echo "[+] VM $VM_NAME frozen as evidence in $EVIDENCE_DIR"
  '';
in {
  config = mkIf cfg.enable {
    environment.systemPackages = [ vm-freeze ];
  };
}
