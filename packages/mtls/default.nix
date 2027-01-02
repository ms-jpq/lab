{
  pkgs,
  src,
  vars,
  ...
}:
let
  utils = import ../utils.nix;
  x509 = pkgs.writeShellScript "x509.sh" (builtins.readFile ../x509/bin/x509.sh);
in
{
  imports = [ ../x509 ];

  tracks = [
    {
      unit = "nginx";
      patterns = [
        "etc/local/credentials/mtls[.]pem[.]age[.]hash"
        "etc/local/credentials/stream[.]d[.]1-mtls[.]nginx[.]age[.]hash"
      ];
      replace = true;
    }
    {
      unit = "nginx";
      patterns = [ "etc/local/mtls/.*" ];
      reload = true;
    }
  ];

  passthru.init-mtls-ca =
    (utils.runCommandInitSecret "mtls.intermediate.key"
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
        ISSUE=(${x509} --mode intermediate --name dog --in-ca-cert "$WORK/intermediate.crt" --out-cert "$WORK/tmp.crt")
        sudo -- cat -- "$SECRETS/intermediate.key.asc" | sq --batch --quiet decrypt | "''${ISSUE[@]}"
        openssl x509 -in /dev/stdin -addtrust serverAuth -addtrust clientAuth -out "$WORK/mtls.intermediate.crt" < "$WORK/tmp.crt"
      ''
    ).overrideAttrs
      (prev: {
        text = prev.text + ''
          mv -f -- "$WORK/mtls.intermediate.crt" .facts/
          ln -f -- .facts/mtls.intermediate.crt .encrypted/
        '';
      });

  out =
    utils.runCommandPost "mtls"
      {
        inherit pkgs src;
        nativeBuildInputs = with pkgs; [
          gnupg
          sequoia-chameleon-gnupg
          openssl
          util-linux
        ];
      }
      ''
        FACTS="$(${vars.shell.decryptFacts} | grep -E '^ENV_(INTERNAL_FQDN|MTLS_MODE)=')"
        FQDN="$(sed -E -n -e 's/^ENV_INTERNAL_FQDN=//p' <<< "$FACTS")"
        MODE="$(sed -E -n -e 's/^ENV_MTLS_MODE=//p' <<< "$FACTS")"

        : "''${FQDN:?}"
        [[ $MODE == @(server|peer) ]]

        mkdir -p -- "$out/etc/local/mtls"
        CA=${vars.encrypted}/mtls.intermediate.crt
        cp -f -- "$CA" "$out/etc/local/mtls/intermediate.crt"

        ISSUE=(
          ${x509}
          --mode "$MODE"
          --name "$FQDN"
          --in-ca-cert "$CA"
          --out-cert ./peer.crt
        )
        KEY="$(${vars.shell.gpgDecrypt} < ${vars.encrypted}/mtls.intermediate.key.asc | "''${ISSUE[@]}")"
        printf -- '%s\n' "$(< './peer.crt')" "$KEY" | ${vars.shell.ageEncrypt "mtls.pem"} '';
}
