{ config, pkgs, ... }:
{
  imports = [
    ../fs
    ../sanoid
  ];

  nixos = {
    networking.hostId = pkgs.lib.mkDefault (
      builtins.substring 0 8 (builtins.hashString "sha256" config.networking.hostName)
    );
    boot.supportedFilesystems = [ "zfs" ];
    services.zfs.trim.enable = false;
  };
}
