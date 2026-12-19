{ pkgs, watch, ... }:
{
  packages = with pkgs; [
    k9s
    nftables
  ];

  nixos = {
    services.k3s.enable = true;
    systemd.services.k3s.restartTriggers = watch "local/default/k3s[.]env";
  };
}
