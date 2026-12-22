{ pkgs, tracks, ... }:
{
  imports = [
    ../chrony
    ../dnsmasq
    ../squid
    ../unbound
    ../vnet
  ];

  nixos = {
    environment.systemPackages = with pkgs; [
      microsocks
      ndisc6
      wireguard-tools
    ];
    systemd.packages = with pkgs; [ wireguard-tools ];

    services.dnsdist.enable = true;
    systemd.services = pkgs.lib.mkMerge [
      { dnsdist.serviceConfig.ExecSearchPath = "${pkgs.dnsdist}/bin"; }
      (tracks [
        {
          unit = "0-microsocks";
          nixValues = [ pkgs.microsocks ];
          replace = true;
        }
        {
          unit = "1-tc@";
          nixValues = [ pkgs.iproute2 ];
          replace = true;
        }
        {
          unit = "1-wg-ddns@";
          replace = true;
        }
        {
          unit = "6-cgi-tc.sh@";
          replace = true;
        }
        {
          unit = "dnsdist";
          patterns = [ "etc/local/dnsdist/.*" ];
          replace = true;
          nixValues = [ pkgs.dnsdist ];
        }
        {
          unit = "1-lan@";
          patterns = [
            "etc/local/router/@[.]network[.]d/.*"
            "etc/local/vnet/@[.]network"
            "etc/local/vnet/@[.]netdev"
          ];
          replace = true;
        }
        {
          unit = "2-dnsmasq@";
          patterns = [
            "etc/local/router/forward[.]conf"
            "lib/libexec/router/port-fwd[.]sh"
          ];
          replace = true;
        }
        {
          unit = "1-tc@";
          patterns = [ "etc/local/default/([^/]+)[.]tc[.]env" ];
        }
      ])
    ];
  };
}
