{ config, lib, pkgs, ... }:

with lib;

let
  cfg = config.azd.tools;
in {
  config = mkIf cfg.utilities.enable {
    environment.systemPackages = with pkgs; [
      exiftool            # Metadata analysis
      p7zip               # Archive extraction
      jq                  # JSON processor
      file                # File type identification
      # --- Require verification in nixpkgs 24.05 ---
      # unhide            # TODO: verify attr name
      # chkrootkit        # TODO: verify attr name
      # pev               # TODO: likely not in nixpkgs, needs custom packaging
      # hashcat           # TODO: verify availability
    ];
  };
}
