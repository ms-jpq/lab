{
  renderer =
    pkgs:
    let
      source = pkgs.lib.fileset.toSource {
        root = ../.;
        fileset = pkgs.lib.fileset.unions [
          ./unix/bin/m4.sh
          ./unix/share/libexec/m4-defs.awk
          ./unix/share/m4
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

  initSharedLocalSecret =
    {
      pkgs,
      vars,
      name,
      file,
      runtimeInputs,
      command,
    }:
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

        DST=.encrypted/${file}.asc
        if [[ -f $DST ]]; then
          exit 0
        fi

        WORK="$(mktemp -d)"
        trap 'rm -fr -- "$WORK"' EXIT

        {
          ${command { out = "$WORK"; }}
        } | ${vars.shell.gpgEncrypt} > "$WORK/encrypted.asc"

        mv --no-clobber -- "$WORK/encrypted.asc" "$DST"
      '';
    };

  ageEncrypt =
    {
      pkgs,
      src,
      vars,
      file,
      nativeBuildInputs,
      command,
    }:
    pkgs.runCommand "${baseNameOf src}-${vars.machine}"
      {
        nativeBuildInputs = [
          pkgs.age
          pkgs.b3sum
          pkgs.gnupg
        ]
        ++ nativeBuildInputs;
      }
      ''
        set -Eeuo pipefail
        shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

        mkdir -p -- "$out/etc/local/credentials"
        {
          ${command { out = "$out"; }}
        } > ./credential

        DST="$out/etc/local/credentials/${file}.age"
        ${vars.shell.ageEncrypt} < ./credential > "$DST"
        b3sum --no-names < ./credential > "$DST.hash"

        (
          umask 000
          cp --recursive -- ${src}/. "$out/"
        )
      '';
}
