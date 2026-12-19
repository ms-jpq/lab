{ pkgs, trackEtc, ... }:
{
  packages = with pkgs; [
    nfs-utils
  ];

  nixos = {
    services.nfs.server.enable = true;
    systemd.services.nfs-server = {
      restartTriggers = trackEtc { pattern = "nfs[.]conf[.]d/.*"; };
      reloadTriggers = trackEtc { pattern = "local/default/.*[.]nfs-server[.]env"; };
    };
  };
}
