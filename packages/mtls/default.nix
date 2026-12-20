{
  pkgs,
  src,
  vars,
  tracks,
  ...
}:
let
  localCert = pkgs.runCommand "local-cert.sh" { } ''
    set -Eeuo pipefail
    shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

    cp -- ${../local-certs/bin/local-cert.sh} "$out"
    patchShebangs --build "$out"
  '';
in
{
  imports = [ ../local-certs ];

  nixos.systemd.services = tracks [
    {
      unit = "nginx";
      pattern = "etc/local/(default/.*[.]mtls[.]env|mtls/.*)";
      reload = true;
    }
  ];

  out =
    let
      inherit (vars) machine shellDecrypt shellEncrypt;
      encryptedCA = pkgs.lib.escapeShellArg "${vars.encrypted}/mtls.ca.pem.asc";
      peerName = pkgs.lib.escapeShellArg "${machine}.home.arpa";
    in
    pkgs.runCommand "mtls-${machine}"
      {
        nativeBuildInputs = with pkgs; [
          age
          b3sum
          gnupg
          openssl
          util-linux
        ];
      }
      ''
        set -Eeuo pipefail
        shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

        mkdir -p -- "$out/etc/local/"{mtls,credentials}

        ${shellDecrypt} < ${encryptedCA} > ca.pem

        ISSUE=(
          ${localCert}
          --mode peer
          --name ${peerName}
          --in-ca-pem ca.pem
          --out-trust-anchor "$out/etc/local/mtls/ca.crt"
          --out-cert peer.crt
          --out-key peer.key
          --out-pem /dev/stdout
        )
        DST="$out/etc/local/credentials/mtls.pem.age"
        DATA="$("''${ISSUE[@]}")"

        ${shellEncrypt} <<< "$DATA" > "$DST"
        b3sum --no-names <<< "$DATA" > "$DST.hash"

        cp -r -- ${src}/. "$out/"
      '';

  passthru.init-ca = pkgs.writeShellApplication {
    name = "mtls-ca";
    runtimeInputs = with pkgs; [
      coreutils
      gnupg
      openssl
      util-linux
    ];
    text = ''
      set -Eeuo pipefail
      shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

      CA=.encrypted/mtls.ca.pem.asc
      if [[ -f $CA ]]; then
        exit 0
      fi

      WORK="$(mktemp -d)"
      trap 'rm -fr -- "$WORK"' EXIT

      ${localCert} --mode ca --name lab --out-cert "$WORK/ca.crt" --out-key "$WORK/ca.key" --out-pem /dev/stdout | gpg --batch --default-recipient-self --armor --encrypt > "$WORK/ca.asc"

      mv --no-clobber -- "$WORK/ca.asc" "$CA"
    '';
  };
}
