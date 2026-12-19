{ pkgs, watch, ... }:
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
      "2-dnsmasq@".restartTriggers = watch "local/dnsmasq/.*";
    };
  };
}
