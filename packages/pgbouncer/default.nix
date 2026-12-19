{ pkgs, tracks, ... }:
{
  packages = with pkgs; [ pgbouncer ];

  nixos = {
    services.pgbouncer.enable = true;
    systemd.services = tracks [
      {
        pattern = "etc/local/default/.*[.]postgresql[.]env";
        reload = true;
      }
    ];
  };
}
