{ pkgs, tracks, ... }:
{
  imports = [ ../mtls ];

  nixos = {
    environment.systemPackages = with pkgs; [ pgbouncer ];

    services.pgbouncer.enable = true;
    systemd.services = pkgs.lib.mkMerge [
      { pgbouncer.restartTriggers = pkgs.lib.mkForce [ pkgs.pgbouncer ]; }
      (tracks [
        {
          pattern = "etc/local/pgbouncer/(main[.]ini|pg_hba[.]conf)";
          reload = true;
        }
      ])
    ];
  };
}
