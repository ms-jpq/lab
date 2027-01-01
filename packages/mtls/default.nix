{
  pkgs,
  src,
  vars,
  ...
}:
let
  utils = import ../utils.nix;
  localCert = pkgs.writeShellScript "x509.sh" (builtins.readFile ../local-certs/bin/x509.sh);
in
{
  imports = [ ../local-certs ];

  tracks = [
    {
      unit = "nginx";
      patterns = [ "etc/local/credentials/mtls[.]pem[.]age[.]hash" ];
      replace = true;
    }
    {
      unit = "nginx";
      patterns = [ "etc/local/mtls/.*" ];
      reload = true;
    }
  ];

  passthru.init-mtls-ca =
    (utils.runCommandInitSecret "mtls.ca.key"
      {
        inherit pkgs vars;
        name = "mtls-ca";
        runtimeInputs = with pkgs; [
          openssl
          util-linux
        ];
      }
      ''
        SECRETS="$HOME/.local/secrets"
        sudo -- cat -- "$SECRETS/intermediate.crt" | openssl x509 -out "$WORK/intermediate.crt"
        ISSUE=(${localCert} --mode intermediate --name dog --in-ca-cert "$WORK/intermediate.crt" --out-cert "$WORK/mtls.ca.crt")
        sudo -- cat -- "$SECRETS/intermediate.key.asc" | sq --batch --quiet decrypt | "''${ISSUE[@]}"
      ''
    ).overrideAttrs
      (prev: {
        text = prev.text + ''
          mv -f -- "$WORK/mtls.ca.crt" .facts/
          ln -f -- .facts/mtls.ca.crt .encrypted/
      '';
      });

  out =
    utils.runCommandPost "mtls"
      {
        inherit pkgs src;
        nativeBuildInputs = with pkgs; [
          sequoia-chameleon-gnupg
          openssl
          util-linux
        ];
      }
      ''
        FACTS="$(${vars.shell.decryptFacts} | grep -E '^ENV_(INTERNAL_FQDN|MTLS_MODE)=')"
        FQDN="$(sed -E -n 's/^ENV_INTERNAL_FQDN=//p' <<< "$FACTS")"
        MODE="$(sed -E -n 's/^ENV_MTLS_MODE=//p' <<< "$FACTS")"

        : "''${FQDN:?}"
        [[ $MODE == @(server|peer) ]]

        mkdir -p -- "$out/etc/local/mtls"
        ${vars.shell.gpgDecrypt} < ${vars.encrypted}/mtls.ca.pem.asc > ./ca.pem

        ISSUE=(
          ${localCert}
          --mode "$MODE"
          --name "$FQDN"
          --in-ca-pem ./ca.pem
          --out-trust-anchor "$out/etc/local/mtls/ca.crt"
          --out-cert ./peer.crt
          --out-key ./peer.key
          --out-pem /dev/stdout
        )
        "''${ISSUE[@]}" | ${vars.shell.ageEncrypt "mtls.pem"}
      '';
}
