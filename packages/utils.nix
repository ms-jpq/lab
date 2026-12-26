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

  postProcess =
    {
      pkgs,
      src,
      nativeBuildInputs ? [ ],
      shellSnippet,
    }:
    pkgs.runCommand "${baseNameOf src}-post-process" { inherit nativeBuildInputs; } ''
      set -Eeuo pipefail
      shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

      mkdir -p -- "$out"
      cp -R -- ${src}/. "$out/"
      chmod -R u+w -- "$out"

      ${shellSnippet { out = "$out"; }}
    '';

  initSharedLocalSecret =
    {
      pkgs,
      vars,
      name,
      runtimeInputs,
      shellSnippets,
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

        ${pkgs.lib.concatMapAttrsStringSep "\n" (fileName: snippet: ''
          (
            DST=".encrypted/${fileName}.asc"
            if [[ -f $DST ]]; then
              exit 0
            fi

            mkdir -p -- "''${DST%/*}"
            WORK="$(mktemp -d)"
            trap 'rm -fr -- "$WORK"' EXIT

            {
              ${snippet { out = "$WORK"; }}
            } | ${vars.shell.gpgEncrypt} > "$WORK/encrypted.asc"

            mv --no-clobber -- "$WORK/encrypted.asc" "$DST"
          )
        '') shellSnippets}
      '';
    };

  ageEncrypt =
    {
      pkgs,
      src,
      vars,
      nativeBuildInputs,
      shellSnippets,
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
        ${pkgs.lib.concatMapAttrsStringSep "\n" (fileName: snippet: ''
          (
            ${snippet { out = "$out"; }}
          ) > ./credential

          DST="$out/etc/local/credentials/${fileName}.age"
          ${vars.shell.ageEncrypt} < ./credential > "$DST"
          b3sum --no-names < ./credential > "$DST.hash"
        '') shellSnippets}

        (
          umask 000
          cp --recursive -- ${src}/. "$out/"
        )
      '';
}
