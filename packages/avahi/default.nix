{ ... }:
{
  tracks = [
    {
      unit = "avahi-daemon";
      patterns = [ "etc/avahi/services/.*[.]service" ];
    }
  ];

  nixos = {
    services.avahi.enable = true;
  };
}
