{ tracks, ... }:
{
  packages = [ ];

  nixos = {
    services.avahi.enable = true;
    systemd.services = tracks [
      {
        unit = "avahi-daemon";
        pattern = "etc/avahi/services/.*[.]service";
      }
    ];
  };
}
