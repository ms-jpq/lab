{ ... }:
{
  nixos = {
    boot.supportedFilesystems = [ "xfs" ];
    systemd.services.xfs_scrub_all.serviceConfig.StateDirectory = "xfsprogs";
  };
}
