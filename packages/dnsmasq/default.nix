{ pkgs, ... }:
{
  packages = [
    pkgs.coreutils
    pkgs.dnsmasq
    pkgs.findutils
    pkgs.gettext
    pkgs.moreutils
  ];

  nixos = {
    services.dnsmasq = {
      enable = true;
      resolveLocalQueries = false;
    };
    systemd.services.dnsmasq.enable = false;
  };
}
