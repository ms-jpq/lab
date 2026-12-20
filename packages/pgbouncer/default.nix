{ pkgs, tracks, ... }:
{
  nixos = {
    environment.systemPackages = with pkgs; [ pgbouncer ];

    services.pgbouncer.enable = true;
    systemd.services = tracks [
      {
        pattern = "etc/local/pgbouncer/.*[.]ini";
        reload = true;
      }
    ];
  };
}
