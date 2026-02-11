{ config, lib, pkgs, ... }:

{
  azd = {
    tools = {
      memory.enable    = true;
      malware.enable   = true;
      disk.enable      = false;
      network.enable   = false;
      reversing.enable = false;
      utilities.enable = true;
      mobile.enable    = false;
    };

    network.mode = "controlled";
    vms.enable   = false;
    ai.enable    = false;
  };
}
