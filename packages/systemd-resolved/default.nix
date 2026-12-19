{ trackEtc, ... }:
{
  packages = [ ];

  nixos = {
    services.resolved.enable = true;
    systemd.services.systemd-resolved.reloadTriggers = trackEtc {
      pattern = "systemd/(resolved[.]conf[.]d|dns-delegate[.]d|dnssd)/.*";
    };
  };
}
