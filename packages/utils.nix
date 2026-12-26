{
  renderer =
    pkgs:
    let
      source = pkgs.lib.fileset.toSource {
        root = ../.;
        fileset = pkgs.lib.fileset.unions [
          ./unix/lib/libexec/m4
          ../libexec/render.sh
        ];
      };
    in
    pkgs.runCommand "renderer" { } ''
      set -Eeuo pipefail
      shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

      cp --recursive -- ${source} "$out"
      patchShebangs --build "$out"
    '';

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
        pkgs.gnupg
      ]
      ++ runtimeInputs;
      text = ''
        set -Eeuo pipefail
        shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

        DST=".encrypted/${fileName}.asc"
        if [[ -f $DST ]]; then
          exit 0
        fi

        mkdir -p -- "''${DST%/*}"
        WORK="$(mktemp -d)"
        trap 'rm -fr -- "$WORK"' EXIT

        {
          ${command}
        } | ${vars.shell.gpgEncrypt} > "$WORK/encrypted.asc"

        mv --no-clobber -- "$WORK/encrypted.asc" "$DST"
      '';
    };
}
