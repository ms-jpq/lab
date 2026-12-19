{ pkgs, watch, ... }:
{
  packages = with pkgs; [ ttyd ];

  nixos = {
    services.ttyd = {
      enable = true;
      writeable = true;
    };
    systemd.services.ttyd.restartTriggers = watch "local/default/ttyd[.]env";
  };
}
