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
        unit = "ttyd";
        pattern = "etc/local/default/ttyd[.]env";
      }
    ];
  };
}
