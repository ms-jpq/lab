{ src, encrypted }:
let
  buildInputs = import ../packages/nix/etc/local/nix/libexec/build-inputs.nix;
  tools = import ./tools.nix;
  inherit (tools) pkgs;
  inherit (pkgs) lib;

  machine = baseNameOf src;

  readSSHKey = ''sed -n -E -e "s/^ENV_SSH_PUBKEY='?([^']*)'?$/\1/p" | tail -n 1'';

  vars = {
    inherit machine encrypted;
    encryptedFacts = lib.escapeShellArg "${encrypted}/${machine}.env.asc";
    shellDecrypt =
      let
        publicKeyring = lib.escapeShellArg "${encrypted}/${machine}.public.gpg";
      in
      "gpg --batch --quiet --no-autostart --no-default-keyring --keyring ${publicKeyring} --decrypt";
    shellEncrypt = lib.trim ''
      {
        SSH_PUBKEY="$(${vars.shellDecrypt} < ${vars.encryptedFacts} | ${readSSHKey})"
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
    lib.concatMap collect (module.imports or [ ])
    ++ [
      {
        name = "${baseNameOf (dirOf src)}/${baseNameOf src}";
        path = module.out or src;
      }
    ];

  stage = pkgs.linkFarm "sources" (lib.unique (collect src));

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
    nativeBuildInputs = [ tools.default ];
  }
  ''
    set -Eeuo pipefail
    shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

    cp --recursive -- ${renderer} ./renderer
    patchShebangs --build ./renderer

    mkdir -p -- work/{var,machines}
    cd -- work

    ln -sTnfr -- ${tools.default} var/nix
    ln -sTnfr -- ${encrypted} .encrypted
    ln -snfr -- ${../machines}/*/ machines/
    rsync --recursive --relative --links --perms --chmod=u+w -- ${stage}/./*/*/ .

    shopt -u failglob
    for LINK in machines/${machine}/etc/local/credentials/'!'*.asc; do
      NAME="''${LINK##*/!}"
      ${vars.shellDecrypt} < "$LINK" > "''${LINK%/*}/''${NAME%.asc}"
      rm -f -- "$LINK"
    done

    KEY="$(${vars.shellDecrypt} < ${vars.encryptedFacts} | tee -- ./mach.env | ${readSSHKey})"
    ../renderer/libexec/render.sh . ./mach.env "$KEY"

    FLAKE="$out/etc/local/nix"
    mkdir -p -- "$FLAKE/machines"
    rsync --relative --recursive --links --ignore-missing-args --remove-source-files -- {machines/${machine},packages/*}/./{etc/local/nix,etc/nixos,root,var,media} "$out/"

    mv -- packages "$FLAKE/"
    mv -- machines/${machine} "$FLAKE/machines/"
  ''
