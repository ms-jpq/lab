{ track, ... }:
{
  packages = [ ];

  nixos = {
    services.resolved.enable = true;
    systemd.services.systemd-resolved.reloadTriggers = track {
      pattern = "etc/systemd/(resolved[.]conf[.]d|dns-delegate[.]d|dnssd)/.*";
    };
  };
}
