{ track, ... }:
{
  packages = [ ];

  nixos = {
    services.avahi.enable = true;
    systemd.services.avahi-daemon.restartTriggers = track {
      pattern = "etc/avahi/services/.*[.]service";
    };
  };
}
