{ pkgs, watch, ... }:
{
  packages = with pkgs; [
    dnsdist
    microsocks
    ndisc6
    wireguard-tools
  ];

  nixos = {
    services.dnsdist.enable = true;
    systemd.services = watch {
      template = "1-tc@";
      pattern = "local/default/([^/]+)[.]tc[.]env";
    };
  };
}
