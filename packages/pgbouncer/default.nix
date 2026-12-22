{ pkgs, ... }:
{
  imports = [ ../mtls ];

  tracks = [
    {
      nixValues = [ pkgs.pgbouncer ];
      replace = true;
    }
    {
      patterns = [
        "etc/local/pgbouncer/main[.]ini"
        "etc/local/pgbouncer/pg_hba[.]conf"
      ];
      reload = true;
    }
  ];

  nixos = {
    environment.systemPackages = with pkgs; [ pgbouncer ];

    services.pgbouncer.enable = true;
  };
}
