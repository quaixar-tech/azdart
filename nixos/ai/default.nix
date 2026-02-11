{ config, lib, pkgs, ... }:

with lib;

let
  cfg = config.azd.ai;
in {
  imports = [
    ./ollama.nix
    ./whisper.nix
    ./ocr.nix
  ];

  options.azd.ai = {
    enable = mkEnableOption ''
      AI plugin for triage and assistance.
      AI results are auxiliary suggestions, NOT forensic evidence.
      They are not part of the evidentiary core.
      Enable explicitly with: azd setup ai
    '';

    acceleration = mkOption {
      type = types.enum [ "cpu" "cuda" "rocm" ];
      default = "cpu";
      description = "GPU acceleration backend";
    };
  };
}
