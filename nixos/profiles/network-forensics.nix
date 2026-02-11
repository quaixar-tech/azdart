{ config, lib, pkgs, ... }:

{
  azd = {
    tools = {
      network.enable   = true;
      malware.enable   = false;
      memory.enable    = false;
      disk.enable      = false;
      reversing.enable = false;
      utilities.enable = true;
      mobile.enable    = false;
    };

    network.mode = "controlled";
    vms.enable   = false;
    ai.enable    = false;
  };
}
