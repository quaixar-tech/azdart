{ config, lib, pkgs, ... }:

{
  azd = {
    tools = {
      disk.enable      = true;
      memory.enable    = true;
      network.enable   = false;
      malware.enable   = false;
      reversing.enable = false;
      utilities.enable = true;
      mobile.enable    = false;
    };

    network.mode = "controlled";
    vms.enable   = false;
    ai.enable    = false;
  };
}
