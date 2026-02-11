{ config, lib, pkgs, ... }:

with lib;

let
  cfg = config.azd.tools;
in {
  config = mkIf cfg.memory.enable {
    environment.systemPackages = with pkgs; [
      yara                # Pattern matching for malware
      # --- Require verification in nixpkgs 24.05 ---
      # volatility3       # TODO: verify attr name (may be python3Packages.volatility3)
    ];
  };
}
