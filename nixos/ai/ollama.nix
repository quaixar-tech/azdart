{ config, lib, pkgs, ... }:

with lib;

let
  cfg = config.azd.ai;
in {
  config = mkIf cfg.enable {
    services.ollama = {
      enable = true;
      # GPU acceleration configured post-install via: azd setup gpu
    };

    environment.systemPackages = with pkgs; [
      ollama
    ];
  };
}
