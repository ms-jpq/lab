{ tracks, ... }:
{
  packages = [ ];

  nixos = {
    systemd.services = tracks [
      {
        unit = "systemd-journald";
        pattern = "etc/systemd/journald[.]conf[.]d/.*";
        reload = true;
      }
    ];
    services.journald.gateway = {
      enable = true;
      merge = true;
    };
  };
}
