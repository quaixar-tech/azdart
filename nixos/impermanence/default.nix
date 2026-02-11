{ config, lib, pkgs, ... }:

with lib;

let
  cfg = config.azd.impermanence;
in {
  options.azd.impermanence = {
    enable = mkEnableOption "Impermanence (ephemeral root filesystem)";
  };

  config = mkIf cfg.enable {
    # Root on tmpfs — wiped every reboot
    fileSystems."/" = {
      device = "none";
      fsType = "tmpfs";
      options = [ "defaults" "size=2G" "mode=755" ];
    };

    # /persist lives on LVM logical volume (azdart/persist).
    # Must be available early so bind mounts work during boot.
    fileSystems."/persist".neededForBoot = mkForce true;

    # Persistent state across reboots
    environment.persistence."/persist" = {
      hideMounts = true;

      directories = [
        "/etc/nixos"
        "/var/log"
        "/var/lib/systemd"
        "/var/lib/nixos"
        "/etc/NetworkManager/system-connections"
      ];

      files = [
        "/etc/machine-id"
        "/etc/ssh/ssh_host_ed25519_key"
        "/etc/ssh/ssh_host_ed25519_key.pub"
        "/etc/ssh/ssh_host_rsa_key"
        "/etc/ssh/ssh_host_rsa_key.pub"
      ];
    };

    # Forensic user home persistence
    environment.persistence."/persist".users.azd = {
      directories = [
        ".gnupg"
        ".ssh"
        ".config"
        ".local/share"
        "cases"
      ];
    };
  };
}
