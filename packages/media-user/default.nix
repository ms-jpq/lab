{ ... }:
{
  nixos.users = rec {
    groups.media.gid = 1000;
    users.media = {
      isSystemUser = true;
      uid = groups.media.gid;
      group = "media";
      home = "/home/mnt";
      createHome = true;
      homeMode = "0700";
    };
  };
}
