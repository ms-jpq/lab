{ ... }:
{
  imports = [
    ../fs
    ../sanoid
  ];

  nixos = {
    boot.supportedFilesystems = [ "zfs" ];
    services.zfs.trim.enable = false;
  };
}
