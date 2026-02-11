{ config, lib, pkgs, ... }:

with lib;

let
  cfg = config.azd.ai;
in {
  config = mkIf cfg.enable {
    environment.systemPackages = with pkgs; [
      # --- Require verification in nixpkgs 24.05 ---
      # openai-whisper-cpp  # TODO: verify attr name (may be whisper-cpp or whisper-cppm)
    ];
  };
}
