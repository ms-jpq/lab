{ pkgs, tracks, ... }:
{
  packages = with pkgs; [
    dnsmasq
  ];

  nixos = {
    services.dnsmasq = {
      enable = true;
      resolveLocalQueries = false;
    };
    systemd.services = {
      dnsmasq.enable = false;
    }
    // tracks [
      {
        unit = "2-dnsmasq@";
        pattern = "etc/local/credentials/1-cname[.]conf[.]enc";
      }
    ];
  };
}
