{ pkgs, trackEtc, ... }:
{
  packages = with pkgs; [
    dnsdist
    microsocks
    ndisc6
    wireguard-tools
  ];

  nixos = {
    services.dnsdist.enable = true;
    systemd.services = trackEtc {
      template = "1-tc@";
      pattern = "local/default/([^/]+)[.]tc[.]env";
    };
  };
}
