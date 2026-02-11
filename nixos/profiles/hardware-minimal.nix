# Minimal hardware configuration for builds and VMs.
# Real installations must replace this with their own hardware-configuration.nix.
#
# Matches the LVM-over-LUKS2 layout created by `azd setup install`:
#   VG azdart → system (/) + persist (/persist) + swap

{ config, lib, pkgs, modulesPath, ... }:

{
  imports = [
    "${modulesPath}/profiles/qemu-guest.nix"
  ];

  boot.initrd.luks.devices."azd-crypt" = {
    device = "/dev/disk/by-label/AZDART_LUKS";
    preLVM = true;
  };

  # NixOS system (LVM logical volume)
  fileSystems."/" = {
    device = "/dev/azdart/system";
    fsType = "ext4";
  };

  # EFI boot partition
  fileSystems."/boot" = {
    device = "/dev/disk/by-label/AZDART_BOOT";
    fsType = "vfat";
  };

  # Persistent user data: cases, GPG keys, configs, audit logs.
  # Survives OS reinstalls — only system LV is wiped on upgrade.
  fileSystems."/persist" = {
    device = "/dev/azdart/persist";
    fsType = "ext4";
    options = [ "noatime" ];
    neededForBoot = false;
  };

  swapDevices = [
    { device = "/dev/azdart/swap"; }
  ];
}
