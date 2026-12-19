{ watch, ... }:
{
  packages = [ ];

  nixos = {
    services.resolved.enable = true;
    systemd.services.systemd-resolved.reloadTriggers = watch "systemd/(resolved[.]conf[.]d|dns-delegate[.]d|dnssd)/.*";
  };
}
