{ track, ... }:
{
  packages = [ ];

  nixos = {
    systemd.services.systemd-journald.reloadTriggers = track {
      pattern = "etc/systemd/journald[.]conf[.]d/.*";
    };
    services.journald.gateway = {
      enable = true;
      merge = true;
    };
  };
}
