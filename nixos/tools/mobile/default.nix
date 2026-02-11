{ config, lib, pkgs, ... }:

with lib;

let
  cfg = config.azd.tools;
in {
  config = mkIf cfg.mobile.enable {
    environment.systemPackages = with pkgs; [
      # --- Require verification in nixpkgs 24.05 ---
      # mvt               # TODO: Mobile Verification Toolkit, likely needs pip/custom packaging
    ];
  };
}
