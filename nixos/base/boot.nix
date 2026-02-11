{ config, lib, pkgs, ... }:

{
  boot = {
    loader = {
      systemd-boot.enable = true;
      efi.canTouchEfiVariables = true;
      systemd-boot.configurationLimit = 20;
    };

    initrd.availableKernelModules = [
      "dm_crypt" "dm_mod" "cryptd"
      "aesni_intel" "xts" "sha256_generic"
      "ahci" "nvme" "sd_mod" "usb_storage" "uas"
      "xhci_pci" "ehci_pci" "usbhid"
    ];

    initrd.kernelModules = [ "dm-snapshot" ];

    kernelParams = [
      "lockdown=integrity"
      "quiet"
      "loglevel=3"
    ];

    kernelPackages = pkgs.linuxPackages_hardened;

    blacklistedKernelModules = [
      "bluetooth"
      "btusb"
    ];
  };

  # Sysctl hardening
  boot.kernel.sysctl = {
    "kernel.kptr_restrict" = 2;
    "kernel.dmesg_restrict" = 1;
    "net.core.bpf_jit_harden" = 2;
    "kernel.unprivileged_bpf_disabled" = 1;
    "kernel.yama.ptrace_scope" = 2;
  };
}
