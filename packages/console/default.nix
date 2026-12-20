{ pkgs, tracks, ... }:
{
  nixos = {
    environment.systemPackages = with pkgs; [ ttyd ];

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
