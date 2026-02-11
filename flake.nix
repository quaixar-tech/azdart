{
  description = "Azdart - Reproducible forensic infrastructure for digital evidence";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-24.05";

    impermanence = {
      url = "github:nix-community/impermanence";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    home-manager = {
      url = "github:nix-community/home-manager/release-24.05";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, impermanence, home-manager, ... }:
  let
    system = "x86_64-linux";
    pkgs = import nixpkgs {
      inherit system;
      config.allowUnfree = false;
    };
  in {
    nixosModules = {
      azd-base         = import ./nixos/base;
      azd-impermanence = import ./nixos/impermanence;
      azd-security     = import ./nixos/security;
      azd-evidence     = import ./nixos/evidence;
      azd-audit        = import ./nixos/audit;
      azd-tools        = import ./nixos/tools;
      azd-vms          = import ./nixos/vms;
      azd-ai           = import ./nixos/ai;
      azd-desktop      = import ./nixos/desktop;
    };

    nixosConfigurations.azdart = nixpkgs.lib.nixosSystem {
      inherit system;
      modules = [
        impermanence.nixosModules.impermanence
        self.nixosModules.azd-base
        self.nixosModules.azd-impermanence
        self.nixosModules.azd-security
        self.nixosModules.azd-evidence
        self.nixosModules.azd-audit
        self.nixosModules.azd-tools
        self.nixosModules.azd-vms
        self.nixosModules.azd-ai
        self.nixosModules.azd-desktop
        ./nixos/profiles/default.nix
        ./nixos/profiles/hardware-minimal.nix
      ];
    };

    nixosConfigurations.azd-iso = nixpkgs.lib.nixosSystem {
      inherit system;
      modules = [
        impermanence.nixosModules.impermanence
        self.nixosModules.azd-base
        self.nixosModules.azd-impermanence
        self.nixosModules.azd-security
        self.nixosModules.azd-evidence
        self.nixosModules.azd-audit
        self.nixosModules.azd-tools
        self.nixosModules.azd-vms
        self.nixosModules.azd-ai
        self.nixosModules.azd-desktop
        ./iso/iso-config.nix
      ];
    };

    packages.${system} = {
      azd-cli = pkgs.callPackage ./cli {};
      iso = self.nixosConfigurations.azd-iso.config.system.build.isoImage;
      default = self.packages.${system}.azd-cli;
    };

    checks.${system} = {
      cli = self.packages.${system}.azd-cli;
    };
  };
}
