# Default profile — enables all Azdart modules with sane defaults.
# Used by nixosConfigurations.azdart and the ISO.

{ config, lib, pkgs, ... }:

{
  azd = {
    enable = true;

    network.mode = "controlled";

    impermanence.enable = false;  # Requires real disk layout; enable per-host

    security.enable = true;

    evidence = {
      enable = true;
      autoHash = "sha256";
      signing = true;
    };

    audit = {
      enable = true;
      immutable = true;
      signed = true;
    };

    tools = {
      memory.enable    = true;
      disk.enable      = true;
      network.enable   = true;
      malware.enable   = true;
      reversing.enable = false;
      utilities.enable = true;
      mobile.enable    = false;
    };

    vms.enable     = false;  # Requires KVM; enable per-host
    ai.enable      = false;  # Requires GPU or lots of RAM; enable per-host
    desktop.enable = true;
  };
}
