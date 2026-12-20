{
  src,
  pkgs,
  tools,
  shellrc,
}:
let
  buildInputs = import ../packages/nix/etc/local/nix/libexec/build-inputs.nix;
  inherit (pkgs) lib;

  machine = baseNameOf src;
  encrypted = <encrypted>;
  publicKeyring = lib.escapeShellArg "${encrypted}/${machine}.public.gpg";
  gpgHome = lib.escapeShellArg (toString <gpg-home>);
  shellDecrypt = "gpg --homedir ${gpgHome} --no-permission-warning --batch --quiet --no-autostart --no-default-keyring --keyring ${publicKeyring} --decrypt";
  decryptFacts = "${shellDecrypt} < ${lib.escapeShellArg "${encrypted}/${machine}.env.asc"}";
  readSSHKey = ''sed -n -E -e "s/^ENV_SSH_PUBKEY='?([^']*)'?$/\1/p" | tail -n 1'';

  vars = {
    inherit machine shellDecrypt shellrc;
    shellEncrypt = lib.trim ''
      {
        SSH_PUBKEY="$(${decryptFacts} | ${readSSHKey})"
        age --armor --encrypt --recipient "$SSH_PUBKEY"
      }
    '';
  };

  collect =
    src:
    let
      module = import src (buildInputs {
        inherit pkgs src vars;
      });
    in
    lib.mergeAttrsList (map collect (module.imports or [ ]))
    // {
      "${baseNameOf (dirOf src)}/${baseNameOf src}" = module.out or src;
    };

  stage = pkgs.linkFarm "sources" (
    collect src
    // {
      "var/nix" = tools;
      ".encrypted" = encrypted;
    }
  );

  renderer = lib.fileset.toSource {
    root = ../.;
    fileset = lib.fileset.unions [
      ../packages/unix/bin/m4.sh
      ../packages/unix/share/m4
      ./m4.sh
      ./render.sh
    ];
  };

in
pkgs.runCommand "machine-${machine}"
  {
    nativeBuildInputs = [ tools ];
  }
  ''
    set -Eeuo pipefail
    shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

    cp --recursive -- ${renderer} ./renderer
    patchShebangs --build ./renderer

    mkdir -p -- work/machines
    cd -- work

    ln -snfr -- ${dirOf src}/*/ machines/
    rsync --recursive --relative --links --perms --chmod=u+w -- ${stage}/./{var,.encrypted,machines/*/,packages/*/} .

    shopt -u failglob
    CREDENTIALS=machines/${machine}/etc/local/credentials
    for LINK in "$CREDENTIALS"/'!'*.asc; do
      NAME="''${LINK##*/!}"
      ${shellDecrypt} < "$LINK" > "$CREDENTIALS/''${NAME%.asc}"
      rm -f -- "$LINK"
    done

    SSH_PUBKEY="$(${decryptFacts} | tee -- ./mach.env | ${readSSHKey})"
    ../renderer/libexec/render.sh . ./mach.env "$SSH_PUBKEY"

    FLAKE="$out/etc/local/nix"
    mkdir -p -- "$FLAKE/machines"
    rsync --relative --recursive --links --ignore-missing-args --remove-source-files -- {machines/${machine},packages/*}/./{etc/local/nix,etc/nixos,root,var,media} "$out/"

    mv -- packages "$FLAKE/"
    mv -- machines/${machine} "$FLAKE/machines/"
  ''
