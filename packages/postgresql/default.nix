{ pkgs, ... }:
{
  packages = with pkgs; [
    postgresql_18
    (import ../local-certs { inherit pkgs; }).openssl
    (linkFarm "postgresql-versions" {
      "bin/fs-alloc.sh" = ../btrfs/bin/fs-alloc.sh;
      "lib/postgresql/18" = "${postgresql_18}";
    })
  ];

  nixos = {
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
