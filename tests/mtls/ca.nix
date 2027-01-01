{
  package,
  pkgs,
  setupOpenPGP,
  ...
}:
pkgs.runCommand "test-mtls-ca"
  {
    nativeBuildInputs = [
      (package ../../packages/mtls).passthru.init-mtls-ca
      pkgs.gnupg
      pkgs.sequoia-sq
      pkgs.openssl
      (pkgs.writeShellScriptBin "sudo" ''
        set -Eeuo pipefail
        shopt -s inherit_errexit dotglob nullglob extglob failglob globstar
        exec -- "$@"
      '')
    ];
  }
  ''
    set -Eeuo pipefail
    shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

    ${setupOpenPGP}
    SECRETS="$HOME/.local/secrets"
    mkdir -p .encrypted "$SECRETS"
    openssl req -new -x509 -newkey ML-DSA-65 -noenc -subj /CN=Poodle -addext 'basicConstraints=critical,CA:TRUE' -out "$SECRETS/intermediate.crt" -keyout - |
      sq --batch --quiet encrypt --for-self --signer-self > "$SECRETS/intermediate.key.asc"

    mtls-ca
    CA=.facts/mtls.intermediate.crt
    KEY=.facts/mtls.intermediate.key.asc
    [[ $CA -ef .encrypted/mtls.intermediate.crt ]]
    [[ $KEY -ef .encrypted/mtls.intermediate.key.asc ]]
    grep -qx -- '-----BEGIN PGP MESSAGE-----' "$KEY"
    openssl verify -CAfile "$SECRETS/intermediate.crt" "$CA"
    openssl x509 -in "$CA" -noout -ext basicConstraints | grep -F -- 'CA:TRUE, pathlen:0'
    openssl x509 -in "$CA" -noout -pubkey > ./cert.pub
    gpg --batch --decrypt "$KEY" | openssl pkey -pubout > ./key.pub
    cmp -- ./cert.pub ./key.pub

    cp -- "$KEY" ./original.asc
    mtls-ca
    cmp -- ./original.asc "$KEY"
    touch -- "$out"
  ''
