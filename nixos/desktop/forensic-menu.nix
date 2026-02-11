{ config, lib, pkgs, ... }:

with lib;

let
  cfg = config.azd.tools;

  # Helper to create .desktop entries
  mkEntry = { name, exec, icon, categories }:
    pkgs.makeDesktopItem {
      inherit name exec icon categories;
      desktopName = name;
      terminal = true;
    };

  # --- Desktop entries per category ---

  memoryEntries = optionals cfg.memory.enable [
    (mkEntry {
      name = "YARA";
      exec = "bash -c \"yara --help; exec bash\"";
      icon = "utilities-terminal";
      categories = [ "System" "X-Azdart-Memory" ];
    })
  ];

  diskEntries = optionals cfg.disk.enable [
    (mkEntry {
      name = "Sleuthkit (fls)";
      exec = "bash -c \"fls --help; exec bash\"";
      icon = "drive-harddisk";
      categories = [ "System" "X-Azdart-Disk" ];
    })
    (mkEntry {
      name = "Sleuthkit (mmls)";
      exec = "bash -c \"mmls --help; exec bash\"";
      icon = "drive-harddisk";
      categories = [ "System" "X-Azdart-Disk" ];
    })
    (mkEntry {
      name = "Sleuthkit (icat)";
      exec = "bash -c \"icat --help; exec bash\"";
      icon = "drive-harddisk";
      categories = [ "System" "X-Azdart-Disk" ];
    })
    (mkEntry {
      name = "TestDisk";
      exec = "testdisk";
      icon = "drive-harddisk";
      categories = [ "System" "X-Azdart-Disk" ];
    })
    (mkEntry {
      name = "Foremost";
      exec = "bash -c \"foremost --help; exec bash\"";
      icon = "drive-harddisk";
      categories = [ "System" "X-Azdart-Disk" ];
    })
    (mkEntry {
      name = "ddrescue";
      exec = "bash -c \"ddrescue --help; exec bash\"";
      icon = "drive-harddisk";
      categories = [ "System" "X-Azdart-Disk" ];
    })
  ];

  networkEntries = optionals cfg.network.enable [
    # Wireshark already has its own .desktop — skipped
    (mkEntry {
      name = "tcpdump";
      exec = "bash -c \"tcpdump --help; exec bash\"";
      icon = "network-wired";
      categories = [ "Network" "X-Azdart-Network" ];
    })
    (mkEntry {
      name = "nmap";
      exec = "bash -c \"nmap --help; exec bash\"";
      icon = "network-wired";
      categories = [ "Network" "X-Azdart-Network" ];
    })
    (mkEntry {
      name = "iftop";
      exec = "sudo iftop";
      icon = "network-wired";
      categories = [ "Network" "X-Azdart-Network" ];
    })
    (mkEntry {
      name = "nethogs";
      exec = "sudo nethogs";
      icon = "network-wired";
      categories = [ "Network" "X-Azdart-Network" ];
    })
  ];

  malwareEntries = optionals cfg.malware.enable [
    (mkEntry {
      name = "Binwalk";
      exec = "bash -c \"binwalk --help; exec bash\"";
      icon = "security-high";
      categories = [ "System" "X-Azdart-Malware" ];
    })
    (mkEntry {
      name = "ClamAV Scan";
      exec = "bash -c \"clamscan --help; exec bash\"";
      icon = "security-high";
      categories = [ "System" "X-Azdart-Malware" ];
    })
    (mkEntry {
      name = "Lynis";
      exec = "bash -c \"sudo lynis audit system; exec bash\"";
      icon = "security-high";
      categories = [ "System" "X-Azdart-Malware" ];
    })
    (mkEntry {
      name = "strace";
      exec = "bash -c \"strace --help; exec bash\"";
      icon = "security-high";
      categories = [ "System" "X-Azdart-Malware" ];
    })
    (mkEntry {
      name = "ltrace";
      exec = "bash -c \"ltrace --help; exec bash\"";
      icon = "security-high";
      categories = [ "System" "X-Azdart-Malware" ];
    })
  ];

  reversingEntries = optionals cfg.reversing.enable [
    # Ghidra already has its own .desktop — skipped
    (mkEntry {
      name = "Radare2";
      exec = "r2";
      icon = "application-x-executable";
      categories = [ "Development" "X-Azdart-Reversing" ];
    })
  ];

  utilitiesEntries = optionals cfg.utilities.enable [
    (mkEntry {
      name = "ExifTool";
      exec = "bash -c \"exiftool -ver; exiftool --help; exec bash\"";
      icon = "utilities-terminal";
      categories = [ "Utility" "X-Azdart-Utilities" ];
    })
  ];

  # Always-present Azd CLI entries
  azdEntries = [
    (mkEntry {
      name = "Azd CLI";
      exec = "bash -c \"azd --help; exec bash\"";
      icon = "utilities-terminal";
      categories = [ "Utility" "X-Azdart-Utilities" ];
    })
    (mkEntry {
      name = "Azd Status";
      exec = "bash -c \"azd status; exec bash\"";
      icon = "utilities-terminal";
      categories = [ "Utility" "X-Azdart-Utilities" ];
    })
  ];

in {
  config = mkIf config.azd.desktop.enable {

    # --- XDG menu structure ---
    environment.etc = {
      # Main menu merge file
      "xdg/menus/applications-merged/azdart.menu".text = ''
        <!DOCTYPE Menu PUBLIC "-//freedesktop//DTD Menu 1.0//EN"
          "http://www.freedesktop.org/standards/menu-spec/menu-1.0.dtd">
        <Menu>
          <Name>Applications</Name>
          <Menu>
            <Name>Azdart</Name>
            <Directory>azdart.directory</Directory>
            <Menu>
              <Name>Memory Forensics</Name>
              <Directory>azdart-memory.directory</Directory>
              <Include><Category>X-Azdart-Memory</Category></Include>
            </Menu>
            <Menu>
              <Name>Disk Forensics</Name>
              <Directory>azdart-disk.directory</Directory>
              <Include><Category>X-Azdart-Disk</Category></Include>
            </Menu>
            <Menu>
              <Name>Network Forensics</Name>
              <Directory>azdart-network.directory</Directory>
              <Include><Category>X-Azdart-Network</Category></Include>
            </Menu>
            <Menu>
              <Name>Malware Analysis</Name>
              <Directory>azdart-malware.directory</Directory>
              <Include><Category>X-Azdart-Malware</Category></Include>
            </Menu>
            <Menu>
              <Name>Reverse Engineering</Name>
              <Directory>azdart-reversing.directory</Directory>
              <Include><Category>X-Azdart-Reversing</Category></Include>
            </Menu>
            <Menu>
              <Name>Utilities</Name>
              <Directory>azdart-utilities.directory</Directory>
              <Include><Category>X-Azdart-Utilities</Category></Include>
            </Menu>
          </Menu>
        </Menu>
      '';

      # .directory files (name + icon for each menu entry)
      "xdg/desktop-directories/azdart.directory".text = ''
        [Desktop Entry]
        Type=Directory
        Name=Azdart
        Icon=security-high
      '';
      "xdg/desktop-directories/azdart-memory.directory".text = ''
        [Desktop Entry]
        Type=Directory
        Name=Memory Forensics
        Icon=media-memory
      '';
      "xdg/desktop-directories/azdart-disk.directory".text = ''
        [Desktop Entry]
        Type=Directory
        Name=Disk Forensics
        Icon=drive-harddisk
      '';
      "xdg/desktop-directories/azdart-network.directory".text = ''
        [Desktop Entry]
        Type=Directory
        Name=Network Forensics
        Icon=network-wired
      '';
      "xdg/desktop-directories/azdart-malware.directory".text = ''
        [Desktop Entry]
        Type=Directory
        Name=Malware Analysis
        Icon=security-high
      '';
      "xdg/desktop-directories/azdart-reversing.directory".text = ''
        [Desktop Entry]
        Type=Directory
        Name=Reverse Engineering
        Icon=application-x-executable
      '';
      "xdg/desktop-directories/azdart-utilities.directory".text = ''
        [Desktop Entry]
        Type=Directory
        Name=Utilities
        Icon=utilities-terminal
      '';
    };

    # --- Install all .desktop entries ---
    environment.systemPackages =
      memoryEntries
      ++ diskEntries
      ++ networkEntries
      ++ malwareEntries
      ++ reversingEntries
      ++ utilitiesEntries
      ++ azdEntries;
  };
}
