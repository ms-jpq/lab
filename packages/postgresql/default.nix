{ pkgs, tracks, ... }:
{
  imports = [
    ../btrfs
    ../local-certs
    ../pgbouncer
  ];

  nixos = {
    environment.systemPackages = with pkgs; [
      openssl
      postgresql_18
      (linkFarm "postgresql-versions" {
        "lib/postgresql/18" = "${postgresql_18}";
      })
    ];

    environment.pathsToLink = [ "/lib/postgresql" ];
    systemd.services = tracks [
      {
        unit = "1-postgresql@";
        patterns = [
          "etc/local/postgresql/postgresql[.]conf"
          "etc/local/postgresql/conf[.]d/.*[.]conf"
          "lib/libexec/postgresql/pg-path[.]sh"
        ];
        nixValues = [ pkgs.postgresql_18 ];
        replace = true;
      }
      {
        unit = "1-postgresql@";
        patterns = [
          "etc/local/postgresql/pg_hba[.]conf"
          "etc/local/postgresql/pg_ident[.]conf"
        ];
        reload = true;
      }
    ];
    users = {
      users.postgres = {
        isSystemUser = true;
        group = "postgres";
      };
      groups.postgres = { };
    };
  };
}
