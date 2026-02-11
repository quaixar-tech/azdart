{ config, lib, pkgs, ... }:

{
  azd = {
    tools = {
      mobile.enable    = true;
      disk.enable      = false;
      memory.enable    = false;
      network.enable   = false;
      malware.enable   = false;
      reversing.enable = false;
      utilities.enable = true;
    };

    network.mode = "airgap";
    vms.enable   = false;
    ai.enable    = false;
  };
}
