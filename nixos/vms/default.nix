{ config, lib, pkgs, ... }:

with lib;

let
  cfg = config.azd.vms;
in {
  imports = [
    ./evidence-mode.nix
  ];

  options.azd.vms = {
    enable = mkEnableOption "Forensic VM support (TIER 2)";
  };

  config = mkIf cfg.enable {
    virtualisation.libvirtd = {
      enable = true;
      qemu = {
        package = pkgs.qemu_kvm;
        ovmf.enable = true;
        swtpm.enable = true;
      };
    };

    environment.systemPackages = with pkgs; [
      virt-manager
      virt-viewer
      spice-gtk
    ];

    virtualisation.spiceUSBRedirection.enable = true;

    users.users.azd.extraGroups = [ "libvirtd" ];
  };
}
