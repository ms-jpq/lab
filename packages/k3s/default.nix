{ pkgs, track, ... }:
{
  packages = with pkgs; [
    k9s
    nftables
  ];

  nixos = {
    services.k3s.enable = true;
    systemd.services.k3s.restartTriggers = track { pattern = "etc/local/default/k3s[.]env"; };
  };
}
