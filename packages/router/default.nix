{ pkgs, tracks, ... }:
{
  imports = [
    ../chrony
    ../dnsmasq
    ../squid
    ../unbound
    ../vb
  ];

  nixos = {
    environment.systemPackages = with pkgs; [
      dnsdist
      microsocks
      ndisc6
      wireguard-tools
    ];
    systemd.packages = with pkgs; [
      dnsdist
      wireguard-tools
    ];

    services.dnsdist.enable = true;
    systemd.services = tracks [
      {
        unit = "1-tc@";
        pattern = "etc/local/default/([^/]+)[.]tc[.]env";
      }
    ];
  };
}
