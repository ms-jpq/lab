{ ... }:
{
  imports = [ ../media-user ];

  tracks = [
    {
      patterns = [ "etc/nfs[.]conf[.]d/.*" ];
    }
    {
      patterns = [ "etc/exports[.]d/.*[.]exports" ];
      reload = true;
    }
  ];

  nixos = {
    services.nfs.server.enable = true;
  };
}
