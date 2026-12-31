{
  pkgs,
  src,
  vars,
  ...
}:
let
  utils = import ../utils.nix;
  localCert = pkgs.writeShellScript "local-cert.sh" (
    builtins.readFile ../local-certs/bin/local-cert.sh
  );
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

  nixos.environment.etc."ssh/authorized_keys.d/root".mode = "0444";

  passthru.init-mtls-ca =
    utils.runCommandInitSecret "mtls.ca.pem"
      {
        inherit pkgs vars;
        name = "mtls-ca";
        runtimeInputs = with pkgs; [
          openssh
          openssl
          util-linux
        ];
      }
      ''
        ${localCert} --mode ca --name lab --out-cert "$WORK/ca.crt" --out-key "$WORK/ca.key" --out-ssh-pubkey .encrypted/mtls.ca.pub --out-pem /dev/stdout
      '';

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

        mkdir -p -- "$out/etc/local/mtls" "$out/etc/ssh/authorized_keys.d"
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
        {
          printf -- '%s' 'cert-authority,principals="root" '
          cat -- ${vars.encrypted}/mtls.ca.pub
        } > "$out/etc/ssh/authorized_keys.d/root"
      '';
}
