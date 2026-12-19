{ pkgs, tracks, ... }:
{
  packages = with pkgs; [
    dnsdist
    microsocks
    ndisc6
    wireguard-tools
  ];

  nixos = {
    services.dnsdist.enable = true;
    systemd.services = tracks [
      {
        unit = "1-tc@";
        pattern = "etc/local/default/([^/]+)[.]tc[.]env";
      }
    ];
  };
}
