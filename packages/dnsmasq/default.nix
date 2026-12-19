{ pkgs, trackEtc, ... }:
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
      "2-dnsmasq@".restartTriggers = trackEtc { pattern = "local/dnsmasq/.*"; };
    };
  };
}
