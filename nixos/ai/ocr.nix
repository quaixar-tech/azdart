{ config, lib, pkgs, ... }:

with lib;

let
  cfg = config.azd.ai;
in {
  config = mkIf cfg.enable {
    environment.systemPackages = with pkgs; [
      tesseract           # OCR engine
    ];
  };
}
