{ pkgs, trackEtc, ... }:
{
  packages = with pkgs; [ ttyd ];

  nixos = {
    services.ttyd = {
      enable = true;
      writeable = true;
    };
    systemd.services.ttyd.restartTriggers = trackEtc { pattern = "local/default/ttyd[.]env"; };
  };
}
