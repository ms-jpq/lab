{ pkgs, ... }:
{
  packages = with pkgs; [
    (linkFarm "zfs-fs-helpers" {
      "bin/fs-alloc.sh" = ../btrfs/bin/fs-alloc.sh;
      "bin/fs-dealloc.sh" = ../btrfs/bin/fs-dealloc.sh;
    })
  ];

  nixos = {
    boot.supportedFilesystems = [ "zfs" ];
    services.zfs.trim.enable = false;
  };
}
