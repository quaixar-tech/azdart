{ lib, pkgs, modulesPath, ... }:

{
  imports = [
    "${modulesPath}/installer/cd-dvd/installation-cd-base.nix"
  ];

  isoImage = {
    isoName = lib.mkForce "azdart-azureus-0.6.0-alpha.iso";
    volumeID = lib.mkForce "AZDART";
    appendToMenuLabel = lib.mkForce " Azdart Forensic";
    splashImage = ../assets/wallpaper-login.png;
    efiSplashImage = ../assets/wallpaper-login.png;
  };

  # --- Branding ---
  environment.etc."os-release".text = lib.mkForce ''
    NAME="Azdart"
    ID=azdart
    ID_LIKE=nixos
    VERSION="0.6.0-alpha"
    VERSION_ID="0.6.0-alpha"
    VERSION_CODENAME="azureus"
    PRETTY_NAME="Azdart Azureus 0.6.0-alpha — Forensic Infrastructure"
    HOME_URL="https://github.com/quaixar-tech/azdart"
    BUG_REPORT_URL="https://github.com/quaixar-tech/azdart/issues"
    BUILD_ID="nixos-24.05"
  '';

  environment.etc."issue".text = ''

    \e[1;36m╔═══════════════════════════════════════════════════╗
    ║      \e[1;37mAzdart Azureus v0.6.0-alpha\e[1;36m                    ║
    ║    Forensic Reproducible Infrastructure           ║
    ║    \e[0;36m"Don't trust our word. Trust the math."\e[1;36m        ║
    ║                              \e[0;37mby Quaixar\e[1;36m         ║
    ╚═══════════════════════════════════════════════════╝\e[0m

  '';

  boot.loader.systemd-boot.enable = lib.mkForce false;
  boot.loader.efi.canTouchEfiVariables = lib.mkForce false;

  azd = {
    enable = true;
    network.mode = "controlled";
    desktop.enable = true;
    tools = {
      memory.enable    = true;
      disk.enable      = true;
      network.enable   = true;
      malware.enable   = true;
      utilities.enable = true;
    };
    evidence.enable = true;
    audit.enable    = true;
  };

  # LVM tools for the installer (azd setup install)
  environment.systemPackages = [ pkgs.lvm2 ];

  users.users.nixos = {
    isNormalUser = lib.mkForce false;
    isSystemUser = lib.mkForce true;
    group = lib.mkForce "nogroup";
    createHome = lib.mkForce false;
  };

  users.users.azd.shell = lib.mkForce pkgs.bash;

  services.displayManager.autoLogin = {
    enable = lib.mkForce true;
    user = lib.mkForce "azd";
  };

  # Install shortcut on the live Desktop
  system.activationScripts.installer-shortcut = ''
    mkdir -p /home/azd/Desktop
    cat > /home/azd/Desktop/install-azdart.desktop << 'DESKTOP'
[Desktop Entry]
Type=Application
Name=Install Azdart
Comment=Install Azdart to SSD with LUKS2 encryption
Exec=xfce4-terminal -e 'sudo azd setup install'
Icon=system-software-install
Terminal=false
Categories=System;
DESKTOP
    chmod +x /home/azd/Desktop/install-azdart.desktop
    chown azd:users /home/azd/Desktop/install-azdart.desktop
  '';

  services.getty.helpLine = lib.mkForce ''

    =====================================================
      Azdart Azureus v0.6.0-alpha — Forensic Infrastructure
      "Don't trust our word. Trust the math."

      User: azd  |  Password: azd

      Run 'azd --help' to get started
      Run 'azd status' to check system integrity
    =====================================================

  '';
}
