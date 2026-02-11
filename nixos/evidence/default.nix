{ config, lib, pkgs, ... }:

with lib;

let
  cfg = config.azd.evidence;
in {
  imports = [
    ./hashing.nix
    ./signing.nix
    ./chain-of-custody.nix
  ];

  options.azd.evidence = {
    enable = mkEnableOption "Evidence storage system";

    path = mkOption {
      type = types.str;
      default = "/evidence";
      description = "Base path for evidence storage";
    };

    encryption = mkOption {
      type = types.enum [ "luks2" "none" ];
      default = "luks2";
      description = "Evidence volume encryption";
    };

    autoHash = mkOption {
      type = types.enum [ "sha256" "sha512" "sha3-256" ];
      default = "sha256";
      description = "Automatic hashing algorithm for evidence files";
    };

    signing = mkOption {
      type = types.bool;
      default = true;
      description = "Enable GPG signing of evidence artifacts";
    };
  };

  config = mkIf cfg.enable {
    environment.systemPackages = with pkgs; [
      cryptsetup
      gnupg
      inotify-tools
    ];

    # Ensure evidence directory exists
    systemd.tmpfiles.rules = [
      "d ${toString cfg.path} 0700 azd users -"
    ];
  };
}
