{ config, lib, pkgs, ... }:

with lib;

let
  cfg = config.azd.tools;
in {
  config = mkIf cfg.reversing.enable {
    environment.systemPackages = with pkgs; [
      ghidra              # Disassembler/decompiler
      radare2             # Reversing suite
      # --- Require verification in nixpkgs 24.05 ---
      # cutter            # TODO: verify attr name (may be rizin-cutter or iaito)
    ];
  };
}
