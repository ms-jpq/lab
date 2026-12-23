{ ... }:
{
  imports = [ ../mtls ];

  nixos.users.users.systemd-journal-remote = {
    isSystemUser = true;
    group = "systemd-journal";
  };
}
