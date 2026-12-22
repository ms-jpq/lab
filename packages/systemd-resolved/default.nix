{ tracks, ... }:
{
  nixos = {
    services.resolved.enable = true;
    systemd.services = tracks [
      {
        replace = true;
      }
      {
        patterns = [
          "etc/systemd/resolved[.]conf[.]d/.*"
          "etc/systemd/dns-delegate[.]d/.*"
          "etc/systemd/dnssd/.*"
        ];
        reload = true;
      }
    ];
  };
}
