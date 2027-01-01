let
  runCommandPost =
    name:
    {
      pkgs,
      src,
      nativeBuildInputs ? [ ],
    }:
    command:
    pkgs.runCommand name { inherit nativeBuildInputs; } ''
      set -Eeuo pipefail
      shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

      mkdir -p -- "$out"
      cp -R -- ${src}/. "$out/"
      chmod -R u+w -- "$out"

      ${command}
    '';
in
{
  inherit runCommandPost;

  renderer =
    pkgs:
    runCommandPost "renderer"
      {
        inherit pkgs;
        src = pkgs.lib.fileset.toSource {
          root = ../.;
          fileset = pkgs.lib.fileset.unions [
            ./unix/lib/libexec/m4
            ../libexec/render.sh
          ];
        };
      }
      ''
        patchShebangs --build "$out"
      '';

  runCommandInitSecret =
    fileName:
    {
      pkgs,
      vars,
      name,
      runtimeInputs,
    }:
    command:
    pkgs.writeShellApplication {
      inherit name;
      runtimeInputs = [
        pkgs.coreutils
        pkgs.sequoia-sq
        pkgs.sequoia-chameleon-gnupg
      ]
      ++ runtimeInputs;
      text = ''
        set -Eeuo pipefail
        shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

        DST=".facts/${fileName}.asc"
        LINKED="./.encrypted/${fileName}.asc"
        if [[ -f $DST ]] && [[ -f $LINKED ]]; then
          exit 0
        fi

        mkdir -p -- "''${DST%/*}"
        WORK="$(mktemp -d -- "$DST.XXXXXXXXXX")"
        trap 'rm -fr -- "$WORK"' EXIT

        {
          ${command}
        } | ${vars.shell.gpgEncrypt} > "$WORK/facts.asc"

        mv -f -- "$WORK/facts.asc" "$DST"
        ln -f -- "$DST" "$LINKED"
      '';
    };
}
