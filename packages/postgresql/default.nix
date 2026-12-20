{ pkgs, ... }:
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
    i18n.extraLocales = [ "zh_CN.UTF-8/UTF-8" ];
    users = {
      users.postgres = {
        isSystemUser = true;
        group = "postgres";
      };
      groups.postgres = { };
    };
  };
}
