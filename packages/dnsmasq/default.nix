{ pkgs, ... }:
{
  packages = [
    pkgs.dnsmasq
  ];

  nixos = {
    services.dnsmasq = {
      enable = true;
      resolveLocalQueries = false;
    };
    systemd.services.dnsmasq.enable = false;
  };
}
