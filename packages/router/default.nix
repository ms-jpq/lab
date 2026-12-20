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
      microsocks
      ndisc6
      wireguard-tools
    ];
    systemd.packages = with pkgs; [ wireguard-tools ];

    services.dnsdist.enable = true;
    systemd.services = {
      dnsdist.serviceConfig.ExecSearchPath = "${pkgs.dnsdist}/bin";
    }
    // tracks [
      {
        unit = "1-tc@";
        pattern = "etc/local/default/([^/]+)[.]tc[.]env";
      }
    ];
  };
}
