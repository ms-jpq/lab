{
  pkgs,
  src,
  vars,
  ...
}:
let
  utils = import ../utils.nix;
in
{
  imports = [
    ../btrfs
    ../local-certs
    ../pgbouncer
  ];

  out =
    utils.runCommandPost "postgresql"
      {
        inherit pkgs src;
        nativeBuildInputs = [ pkgs.gnupg ];
      }
      ''
        WANTS="$out/lib/systemd/system/multi-user.target.wants"
        mkdir -p -- "$WANTS"

        PG_CLUSTERS="$(${vars.shell.decryptFacts} | sed -E -n 's/^ENV_PG_CLUSTERS=//p' | tail -n 1)"
        IFS=, read -r -a CLUSTERS <<< "$PG_CLUSTERS"

        for CLUSTER in "''${CLUSTERS[@]}"; do
          CLUSTER="''${CLUSTER//[[:space:]]/}"
          if [[ -n $CLUSTER ]]; then
            ln -sfnT -- ../1-postgresql@.service "$WANTS/1-postgresql@$CLUSTER.service"
          fi
        done
      '';

  tracks = [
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

  nixos = {
    environment = {
      systemPackages = with pkgs; [
        openssl
        postgresql_18
        (linkFarm "postgresql-versions" {
          "lib/postgresql/18" = "${postgresql_18}";
        })
      ];

      pathsToLink = [ "/lib/postgresql" ];
    };
    users = {
      users.postgres = {
        isSystemUser = true;
        group = "postgres";
      };
      groups.postgres = { };
    };
  };
}
