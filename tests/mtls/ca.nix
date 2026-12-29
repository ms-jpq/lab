{ package, pkgs, ... }:
pkgs.runCommand "test-mtls-ca"
  {
    nativeBuildInputs = [
      (package ../../packages/mtls).passthru.init-mtls-ca
      pkgs.gnupg
      pkgs.openssh
      pkgs.openssl
    ];
  }
  ''
    set -Eeuo pipefail
    shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

    export GNUPGHOME="$TMPDIR/gnupg"
    mkdir -m 0700 -- "$GNUPGHOME" ./.encrypted
    trap 'gpgconf --kill all' EXIT
    gpg --batch --passphrase "" --quick-generate-key fixture default default 1d

    mtls-ca
    CA=./.encrypted/mtls.ca.pem.asc
    grep -qx -- '-----BEGIN PGP MESSAGE-----' "$CA"
    gpg --batch --decrypt "$CA" > ./ca.pem
    openssl verify -check_ss_sig -CAfile ./ca.pem ./ca.pem
    openssl x509 -in ./ca.pem -noout -ext basicConstraints | grep -F -- 'CA:TRUE'
    openssl x509 -in ./ca.pem -noout -pubkey > ./cert.pub
    openssl pkey -in ./ca.pem -pubout > ./key.pub
    cmp -- ./cert.pub ./key.pub
    ssh-keygen -i -m PKCS8 -f ./cert.pub > ./expected.pub
    cmp -- ./expected.pub ./.encrypted/mtls.ca.pub

    cp -- "$CA" ./original.asc
    mtls-ca
    cmp -- ./original.asc "$CA"
    cmp -- ./expected.pub ./.encrypted/mtls.ca.pub
    test "$(ls -A -- ./.encrypted)" = $'mtls.ca.pem.asc\nmtls.ca.pub'
    touch -- "$out"
  ''
