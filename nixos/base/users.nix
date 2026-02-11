{ config, lib, pkgs, ... }:

{
  users.users.azd = {
    isNormalUser = true;
    uid = 1000;
    description = "Forensic Analyst";
    extraGroups = [ "wheel" "disk" "libvirtd" "audio" "video" "networkmanager" ];
    initialPassword = "azd";
    shell = pkgs.zsh;
  };

  users.users.root.hashedPassword = "!";

  security.sudo = {
    enable = true;
  };

  programs.zsh.enable = true;
}