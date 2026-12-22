{ pkgs, tracks, ... }:
{
  imports = [ ../mtls ];

  nixos = {
    environment.systemPackages = with pkgs; [ pgbouncer ];

    services.pgbouncer.enable = true;
    systemd.services = tracks [
      {
        pattern = "etc/local/pgbouncer/(main[.]ini|pg_hba[.]conf)";
        reload = true;
      }
    ];
  };
}
