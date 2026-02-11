{ config, lib, pkgs, ... }:

with lib;

let
  cfg = config.azd.tools;
in {
  config = mkIf cfg.disk.enable {
    environment.systemPackages = with pkgs; [
      sleuthkit           # CLI forensic toolkit (fls, icat, mmls...)
      testdisk            # Partition recovery
      foremost            # File carving
      ntfs3g              # NTFS read/write support
      dosfstools          # FAT12/16/32 tools
      exfatprogs          # exFAT tools
      e2fsprogs           # ext2/3/4 tools
      btrfs-progs         # Btrfs tools
      xfsprogs            # XFS tools
      squashfsTools       # SquashFS tools
      udftools            # UDF tools (Blu-ray, optical)
      gptfdisk            # GPT partition tools (gdisk, sgdisk)
      ddrescue            # Forensic disk recovery
      # --- Require verification in nixpkgs 24.05 ---
      # autopsy           # TODO: Java GUI, may not be packaged
      # guymager          # TODO: likely not in nixpkgs
      # bulk_extractor    # TODO: verify exact attr name (bulk-extractor?)
      # dc3dd             # TODO: forensic dd fork, likely not in nixpkgs
    ];
  };
}
