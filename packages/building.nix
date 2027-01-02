{
  src,
  pkgs,
  tools,
  shellrc,
}:
let
  buildInputs = import ./nix/etc/local/nix/libexec/build-inputs.nix;
  inherit (pkgs) lib;

  machine = baseNameOf src;
  encrypted = <encrypted>;
  publicKeyring = lib.escapeShellArg "${encrypted}/machines/${machine}/public.gpg";
  gpgHome = lib.escapeShellArg (toString <gpg-home>);

  gpgDecrypt = lib.removeSuffix "\n" ''
    gpg-sq --homedir ${gpgHome} --no-permission-warning --batch --quiet --no-autostart --no-default-keyring --keyring ${publicKeyring} --decrypt
  '';

  decryptFacts = lib.removeSuffix "\n" ''
    ${gpgDecrypt} < ${lib.escapeShellArg "${encrypted}/machines/${machine}/.env.asc"}
  '';

  onlySSHKey = lib.removeSuffix "\n" ''
    sed -E -n -e "s/^ENV_SSH_PUBKEY='?([^']*)'?$/\1/p" | tail -n 1
  '';

  ageEncrypt = fileName: ''
    (
      DST="$out/etc/local/credentials"/${lib.escapeShellArg fileName}.age
      mkdir -p -- "''${DST%/*}"
      SSH_PUBKEY="$(${decryptFacts} | ${onlySSHKey})"
      COMMANDS=(
        "${pkgs.age}/bin/age --armor --encrypt --recipient ''${SSH_PUBKEY@Q} > ''${DST@Q}"
        "${pkgs.b3sum}/bin/b3sum --no-names > ''${DST@Q}.hash"
      )
      ${pkgs.moreutils}/bin/pee --no-ignore-write-errors "''${COMMANDS[@]}"
    )
  '';

  vars = {
    inherit machine shellrc encrypted;
    shell = {
      inherit ageEncrypt decryptFacts gpgDecrypt;
      gpgEncrypt = "sq --batch --quiet encrypt --for-self --signer-self";
    };
  };

  package =
    src:
    import src (buildInputs {
      inherit pkgs src vars;
    });

  collect =
    src:
    let
      module = package src;
    in
    lib.mergeAttrsList (map collect (module.imports or [ ]))
    // {
      "${baseNameOf (dirOf src)}/${baseNameOf src}" = module.out or src;
    };

  stage = pkgs.linkFarm "sources" (collect src);
  renderer = (import ./utils.nix).renderer pkgs;
  machineHardware = builtins.findFile builtins.nixPath "hardware/${machine}";
in
{
  package = package src;
  build =
    pkgs.runCommand "machine-${machine}"
      {
        nativeBuildInputs = [
          tools
          pkgs.gnupg
        ];
      }
      ''
        set -Eeuo pipefail
        shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

        mkdir -p -- ./work/{machines,var}
        cd -- ./work

        ln -sTnfr -- ${tools} ./var/nix
        ln -sTnfr -- ${encrypted} ./.encrypted
        ln -snfr -- ${dirOf src}/*/ ./machines/
        rsync --recursive --relative --links --perms --chmod=u+w -- ${stage}/./{machines,packages}/*/ ./

        shopt -u failglob
        CREDENTIALS=./machines/${machine}/etc/local/credentials
        for LINK in "$CREDENTIALS"/'!'*.asc; do
          NAME="''${LINK##*/!}"
          ${gpgDecrypt} < "$LINK" > "$CREDENTIALS/''${NAME%.asc}"
          rm -f -- "$LINK"
        done

        PUBKEY="$(${decryptFacts} | tee -- ./mach.env | ${onlySSHKey})"
        for MODE in render encrypt; do
          ${renderer}/libexec/render.sh --mode "$MODE" --src . --dst . --pubkey "$PUBKEY" --credentials '*/etc/local/credentials/*' --facts ./mach.env
        done

        mv -- ./packages/nix/etc/local/nix "$out"
        cp -- ${machineHardware} "$out/hardware-configuration.nix"
        mkdir -- "$out/machines"
        mv -- ./packages "$out/"
        mv -- ./machines/${machine} "$out/machines/"
        find "$out" -type l ! -perm 0777 -exec chmod -h 0777 -- {} +
      '';
}
