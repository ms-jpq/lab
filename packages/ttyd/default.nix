{ pkgs, tracks, ... }:
{
  packages = with pkgs; [ ttyd ];

  nixos = {
    services.ttyd = {
      enable = true;
      writeable = true;
    };
    systemd.services = tracks [
      {
        pattern = "etc/local/default/ttyd[.]env";
      }
    ];
  };
}
