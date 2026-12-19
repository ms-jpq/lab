{ pkgs, trackEtc, ... }:
{
  packages = with pkgs; [
    k9s
    nftables
  ];

  nixos = {
    services.k3s.enable = true;
    systemd.services.k3s.restartTriggers = trackEtc { pattern = "local/default/k3s[.]env"; };
  };
}
