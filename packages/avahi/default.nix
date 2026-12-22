{ tracks, ... }:
{
  nixos = {
    services.avahi.enable = true;
    systemd.services = tracks [
      {
        unit = "avahi-daemon";
        patterns = [ "etc/avahi/services/.*[.]service" ];
      }
    ];
  };
}
