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

  gpgDecrypt = "gpg --homedir ${gpgHome} --no-permission-warning --batch --quiet --no-autostart --no-default-keyring --keyring ${publicKeyring} --decrypt";
  decryptFacts = "${gpgDecrypt} < ${lib.escapeShellArg "${encrypted}/machines/${machine}/.env.asc"}";
  onlySSHKey = ''sed -n -E -e "s/^ENV_SSH_PUBKEY='?([^']*)'?$/\1/p" | tail -n 1'';

  ageEncrypt =
    recipient: fileName:
    lib.trim ''
      (
        DST="$out/etc/local/credentials"/${lib.escapeShellArg fileName}.age
        mkdir -p -- "''${DST%/*}"
        SSH_PUBKEY="$(${recipient})"
        exec {FD}> >(${pkgs.b3sum}/bin/b3sum --no-names > "$DST.hash")
        PID=$!
        tee "/dev/fd/$FD" | ${pkgs.age}/bin/age --armor --encrypt --recipient "$SSH_PUBKEY" > "$DST"
        exec {FD}>&-
        wait "$PID"
      )
    '';

  vars = {
    inherit machine shellrc encrypted;
    shell = {
      inherit decryptFacts gpgDecrypt;
      gpgEncrypt = "gpg --batch --default-recipient-self --armor --encrypt";
      ageEncrypt = ageEncrypt "${decryptFacts} | ${onlySSHKey}";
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
  inherit ageEncrypt;
  package = package src;
  build =
    pkgs.runCommand "machine-${machine}"
      {
        nativeBuildInputs = [ tools ];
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
      '';
}
