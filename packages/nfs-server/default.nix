{ ... }:
{
  imports = [ ../tlshd ];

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
    users = rec {
      groups.nfs-share.gid = 2000;
      users.nfs-share = {
        isSystemUser = true;
        uid = groups.nfs-share.gid;
        group = "nfs-share";
      };
    };
  };
}
