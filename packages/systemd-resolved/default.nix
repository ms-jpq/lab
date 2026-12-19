{ tracks, ... }:
{
  packages = [ ];

  nixos = {
    services.resolved.enable = true;
    systemd.services = tracks [
      {
        pattern = "etc/systemd/resolved[.]conf[.]d/.*";
        reload = true;
      }
      {
        pattern = "etc/systemd/dns-delegate[.]d/.*";
        reload = true;
      }
      {
        pattern = "etc/systemd/dnssd/.*";
        reload = true;
      }
    ];
  };
}
