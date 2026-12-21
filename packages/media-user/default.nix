{ ... }:
{
  nixos.users = {
    groups.media.gid = 1000;
    users.media = {
      isSystemUser = true;
      uid = 1000;
      group = "media";
    };
  };
}
