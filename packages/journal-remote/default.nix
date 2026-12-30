{ ... }:
{
  imports = [ ../mtls ];

  tracks = [
    {
      unit = "1-journal@";
      patterns = [ "lib/libexec/journal-remote/remote-journal[.]sh" ];
      replace = true;
    }
  ];

  nixos.users.users.systemd-journal-remote = {
    isSystemUser = true;
    group = "systemd-journal";
  };
}
