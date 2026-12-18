{ ... }:
{
  packages = [ ];

  nixos.users = {
    users.ssh-fwd = {
      isSystemUser = true;
      group = "ssh-fwd";
    };
    groups.ssh-fwd = { };
  };
}
