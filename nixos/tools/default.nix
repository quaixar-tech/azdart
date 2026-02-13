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

    malware.inetsim.enable = mkOption {
      type = types.bool;
      default = false;
      description = "Enable INetSim internet simulation service for malware analysis";
    };
    malware.inetsim.bindAddress = mkOption {
      type = types.str;
      default = "192.168.122.1";
      description = "Address INetSim listens on (typically the VM bridge IP)";
    };

    malware.redirectTraffic.enable = mkOption {
      type = types.bool;
      default = false;
      description = "Redirect all VM traffic to INetSim via nftables";
    };
    malware.redirectTraffic.interface = mkOption {
      type = types.str;
      default = "virbr0";
      description = "VM bridge interface to intercept traffic from";
    };
    malware.redirectTraffic.subnet = mkOption {
      type = types.str;
      default = "192.168.122.0/24";
      description = "VM subnet whose traffic will be redirected";
    };
    malware.redirectTraffic.excludePorts = mkOption {
      type = types.listOf types.port;
      default = [ 22 ];
      description = "Ports excluded from traffic redirection (e.g. SSH management)";
    };
    malware.redirectTraffic.targetHost = mkOption {
      type = types.str;
      default = "192.168.122.1";
      description = "Host address to redirect captured traffic to";
    };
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
