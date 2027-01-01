{ pkgs, tools, ... }@args:
let
  inherit (pkgs) lib;
  inherit (lib) fileset;
  renderer = (import ../packages/utils.nix).renderer pkgs;
  inputs = import ../packages/nix/etc/local/nix/libexec/build-inputs.nix;
  fixturePackage =
    src:
    import src (inputs {
      inherit pkgs src vars;
    });
  vars = {
    machine = "lab";
    shellrc = "${tools}/share/sh";
    inherit encrypted;
    shell = {
      gpgEncrypt = "cat";
      gpgDecrypt = "cat";
      decryptFacts = "cat ${encrypted}/facts";
      ageEncrypt = fileName: ''
        (
          DST="$out/etc/local/credentials"/${lib.escapeShellArg fileName}.age
          mkdir -p -- "''${DST%/*}"
          cat > ./credential
          ${pkgs.age}/bin/age --armor --encrypt --recipients-file ${encrypted}/host.pub < ./credential > "$DST"
          ${pkgs.b3sum}/bin/b3sum --no-names < ./credential > "$DST.hash"
        )
      '';
    };
  };
  encrypted =
    pkgs.runCommand "lab-test-facts"
      {
        nativeBuildInputs = [
          pkgs.openssh
          (fixturePackage ../packages/openssh).passthru.init-ssh-ca
          pkgs.openssl
          (fixturePackage ../packages/openvpn).passthru.init-tls-crypt
          (fixturePackage ../packages/flux).passthru.init-flux-sops
        ];
      }
      ''
        set -Eeuo pipefail
        shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

        mkdir -p .encrypted/k8s .facts
        ssh-keygen -q -t mldsa44-ed25519 -N "" -f ssh-intermediate.key
        mv ssh-intermediate.key.pub .facts/
        ssh-ca
        ssh-keygen -q -t ed25519 -N "" -f host
        mv host host.pub .encrypted/
        {
          echo ENV_MACHINE=lab
          sed -n -E '/^SEC_FLUX_K8S_S3_ENDPOINT=/d; /^(ENV|SEC)_/p' ${../packages}/**/examples/*.env
          echo SEC_FLUX_K8S_S3_ENDPOINT=192.0.2.1:9000
        } > .encrypted/facts
        CLUSTER="$(sed -n 's/^ENV_K8S_CLUSTER=//p' .encrypted/facts)"
        openssl req -new -x509 -newkey ML-DSA-65 -noenc -subj /CN=dog -addext "basicConstraints=critical,CA:TRUE,pathlen:0" -out .encrypted/mtls.intermediate.crt -keyout .encrypted/mtls.intermediate.key.asc
        ovpn-tls-crypt
        flux-sops "$CLUSTER"
        mv .encrypted "$out"
      '';
in
{
  inherit renderer encrypted fixturePackage;
  setupOpenPGP = ''
    export HOME="$TMPDIR" GNUPGHOME="$TMPDIR/gnupg"
    mkdir -m 0700 -- "$GNUPGHOME"
    trap 'gpgconf --kill all' EXIT
    gpg --batch --passphrase "" --quick-generate-key fixture default default 1d
    gpg --export fixture | sq --batch --quiet cert import
    FINGERPRINT="$(gpg --with-colons --list-keys fixture | awk -F: '$1 == "fpr" && !found++ { print $10 }')"
    CONFIG="$HOME/${
      if pkgs.stdenv.hostPlatform.isDarwin then
        "Library/Application Support/org.Sequoia-PGP.sequoia"
      else
        ".config/sequoia"
    }/sq"
    mkdir -p -- "$CONFIG"
    printf 'encrypt.for-self = ["%s"]\nsign.signer-self = ["%s"]\n' "$FINGERPRINT" "$FINGERPRINT" > "$CONFIG/config.toml"
  '';
  network = import ./network.nix args;
  run =
    name: inputs: sources: script:
    pkgs.runCommand "test-${name}"
      {
        nativeBuildInputs = inputs;
        src = fileset.toSource {
          root = ../.;
          fileset = fileset.unions sources;
        };
      }
      ''
        set -Eeuo pipefail
        shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

        cd -- "$src"
        ${script}
        touch -- "$out"
      '';
}
