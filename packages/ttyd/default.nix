{ pkgs, track, ... }:
{
  packages = with pkgs; [ ttyd ];

  nixos = {
    services.ttyd = {
      enable = true;
      writeable = true;
    };
    systemd.services.ttyd.restartTriggers = track { pattern = "etc/local/default/ttyd[.]env"; };
  };
}
