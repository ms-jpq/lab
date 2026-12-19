{ pkgs, tracks, ... }:
{
  packages = with pkgs; [
    nfs-utils
  ];

  nixos = {
    services.nfs.server.enable = true;
    systemd.services = tracks [
      {
        pattern = "etc/nfs[.]conf[.]d/.*";
      }
      {
        pattern = "etc/local/default/.*[.]nfs-server[.]env";
        reload = true;
      }
    ];
  };
}
