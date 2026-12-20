{
  pkgs,
  src,
  vars,
  tracks,
  ...
}:
{
  imports = [ ../local-certs ];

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
          gnupg
          openssl
          util-linux
        ];
      }
      ''
        set -Eeuo pipefail
        shopt -s inherit_errexit

        mkdir -p -- "$out/etc/local/"{mtls,credentials}

        ${shellDecrypt} < ${encryptedCA} > ca.pem

        ISSUE=(
          bash ${../local-certs/bin/local-cert.sh}
          --mode peer
          --name ${peerName}
          --in-ca-pem ca.pem
          --out-trust-anchor "$out/etc/local/mtls/ca.crt"
          --out-cert peer.crt
          --out-key peer.key
          --out-pem /dev/stdout
        )
        "''${ISSUE[@]}" | ${shellEncrypt} > "$out/etc/local/credentials/mtls.pem.age"

        cp -r -- ${src}/. "$out/"
      '';

  nixos.systemd.services = tracks [
    {
      unit = "nginx";
      pattern = "etc/local/(default/.*[.]mtls[.]env|mtls/.*)";
      reload = true;
    }
  ];
}
