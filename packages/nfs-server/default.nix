{ tracks, ... }:
{
  imports = [ ../media-user ];

  nixos = {
    services.nfs.server.enable = true;
    systemd.services = tracks [
      {
        pattern = "etc/nfs[.]conf[.]d/.*";
      }
      {
        pattern = "etc/exports[.]d/.*[.]exports";
        reload = true;
      }
    ];
  };
}
