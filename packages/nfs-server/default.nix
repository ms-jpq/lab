{ pkgs, track, ... }:
{
  packages = with pkgs; [
    nfs-utils
  ];

  nixos = {
    services.nfs.server.enable = true;
    systemd.services.nfs-server = {
      restartTriggers = track { pattern = "etc/nfs[.]conf[.]d/.*"; };
      reloadTriggers = track { pattern = "etc/local/default/.*[.]nfs-server[.]env"; };
    };
  };
}
