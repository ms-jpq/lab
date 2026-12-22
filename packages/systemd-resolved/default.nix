{ ... }:
{
  tracks = [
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

  nixos = {
    services.resolved.enable = true;
  };
}
