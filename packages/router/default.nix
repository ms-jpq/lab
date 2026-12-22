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
      {
        dnsdist.serviceConfig.ExecSearchPath = "${pkgs.dnsdist}/bin";
        "0-microsocks".restartTriggers = pkgs.lib.mkForce [ pkgs.microsocks ];
        "1-tc@".restartTriggers = pkgs.lib.mkForce [ pkgs.iproute2 ];
        "1-wg-ddns@".restartTriggers = pkgs.lib.mkForce [ ];
        "6-cgi-tc.sh@".restartTriggers = pkgs.lib.mkForce [ ];
      }
      (tracks [
        {
          unit = "dnsdist";
          pattern = "etc/local/dnsdist/.*";
          priority = files: pkgs.lib.mkForce ([ pkgs.dnsdist ] ++ files);
        }
        {
          unit = "1-lan@";
          pattern = "etc/local/router/@[.]network[.]d/.*|etc/local/vnet/@[.]network|etc/local/vnet/@[.]netdev";
          priority = pkgs.lib.mkForce;
        }
        {
          unit = "2-dnsmasq@";
          pattern = "etc/local/router/forward[.]conf|lib/libexec/router/port-fwd[.]sh";
          priority = pkgs.lib.mkForce;
        }
        {
          unit = "1-tc@";
          pattern = "etc/local/default/([^/]+)[.]tc[.]env";
        }
      ])
    ];
  };
}
