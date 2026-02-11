{ config, lib, pkgs, ... }:

with lib;

let
  cfg = config.azd.tools;
in {
  imports = [
    ./memory
    ./disk
    ./network
    ./malware
    ./reversing
    ./utilities
    ./mobile
    ./antiforensics
  ];

  options.azd.tools = {
    enableAll = mkEnableOption "Enable all forensic tool categories";

    memory.enable    = mkOption { type = types.bool; default = true;  description = "Memory forensics (Volatility, YARA)"; };
    disk.enable      = mkOption { type = types.bool; default = true;  description = "Disk forensics (Autopsy, Sleuth Kit)"; };
    network.enable   = mkOption { type = types.bool; default = true;  description = "Network forensics (Wireshark, Zeek)"; };
    malware.enable   = mkOption { type = types.bool; default = true;  description = "Malware analysis (Binwalk, strace)"; };
    reversing.enable = mkOption { type = types.bool; default = false; description = "Reverse engineering (Ghidra, Radare2)"; };
    utilities.enable = mkOption { type = types.bool; default = true;  description = "Forensic utilities (ExifTool, etc.)"; };
    mobile.enable    = mkOption { type = types.bool; default = false; description = "Mobile forensics (MVT)"; };
  };

  config = mkIf cfg.enableAll {
    azd.tools = {
      memory.enable    = true;
      disk.enable      = true;
      network.enable   = true;
      malware.enable   = true;
      reversing.enable = true;
      utilities.enable = true;
      mobile.enable    = true;
    };
  };
}
