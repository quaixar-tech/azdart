{ config, lib, pkgs, ... }:

with lib;

let
  cfg = config.azd.audit;
in {
  imports = [
    ./logging.nix
    ./immutable-logs.nix
    ./siem-export.nix
    ./chained-logs.nix
    ./session-player.nix
  ];

  options.azd.audit = {
    enable = mkEnableOption "Azd audit logging system";

    immutable = mkOption {
      type = types.bool;
      default = true;
      description = "Make logs append-only (non-editable)";
    };

    signed = mkOption {
      type = types.bool;
      default = true;
      description = "Sign audit logs with GPG";
    };

    siem = {
      enable = mkEnableOption "Export to external SIEM";
      endpoint = mkOption {
        type = types.str;
        default = "";
        description = "SIEM endpoint (e.g. syslog.company.com:514)";
      };
    };
  };
}
