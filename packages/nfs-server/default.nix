{ tracks, ... }:
{
  imports = [ ../media-user ];

  nixos = {
    services.nfs.server.enable = true;
    systemd.services = tracks [
      {
        patterns = [ "etc/nfs[.]conf[.]d/.*" ];
      }
      {
        patterns = [ "etc/exports[.]d/.*[.]exports" ];
        reload = true;
      }
    ];
  };
}
