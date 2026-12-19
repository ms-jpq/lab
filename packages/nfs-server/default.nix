{ pkgs, watch, ... }:
{
  packages = with pkgs; [
    nfs-utils
  ];

  nixos = {
    services.nfs.server.enable = true;
    systemd.services.nfs-server = {
      restartTriggers = watch "nfs[.]conf[.]d/.*";
      reloadTriggers = watch "local/default/.*[.]nfs-server[.]env";
    };
  };
}
