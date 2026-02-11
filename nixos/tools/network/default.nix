{ config, lib, pkgs, ... }:

with lib;

let
  cfg = config.azd.tools;
in {
  config = mkIf cfg.network.enable {
    environment.systemPackages = with pkgs; [
      # --- Capture & Analysis ---
      wireshark           # Protocol analysis (GUI + tshark CLI)
      tcpdump             # Packet capture CLI

      # --- Monitoring ---
      iftop               # Live bandwidth per connection
      nethogs             # Bandwidth per process

      # --- Scanning ---
      nmap                # Network scanner / port discovery

      # --- Utilities ---
      netcat-openbsd      # Network swiss army knife

      # --- Require verification in nixpkgs 24.05 ---
      # ngrep             # TODO: verify attr name
      # bandwhich         # TODO: verify attr name
      # masscan           # TODO: verify attr name
      # p0f               # TODO: verify attr name
      # suricata          # TODO: verify attr name (IDS/IPS)
      # ettercap          # TODO: verify attr name
    ];

    # --- Suricata IDS service ---
    # Can be enabled manually: sudo suricata -c /etc/suricata/suricata.yaml -i eth0
  };
}
