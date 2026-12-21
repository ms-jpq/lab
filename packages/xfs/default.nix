{ ... }:
{
  nixos.boot.supportedFilesystems = [ "xfs" ];
  nixos.systemd.services.xfs_scrub_all.serviceConfig.StateDirectory = "xfsprogs";
}
