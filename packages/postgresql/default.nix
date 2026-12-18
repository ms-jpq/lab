{ pkgs, ... }:
{
  packages = with pkgs; [
    bash
    coreutils
    findutils
    gnused
    jq
    moreutils
    postgresql_18
    util-linux
    (import ../local-certs { inherit pkgs; }).openssl
    (linkFarm "postgresql-versions" {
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
