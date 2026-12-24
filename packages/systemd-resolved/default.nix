{ ... }:
{
  tracks = [
    {
      replace = true;
    }
    {
      patterns = [
        "lib/systemd/resolved[.]conf[.]d/.*"
        "lib/systemd/dns-delegate[.]d/.*"
        "lib/systemd/dnssd/.*"
      ];
      reload = true;
    }
  ];

  nixos = {
    services.resolved.enable = true;
  };
}
