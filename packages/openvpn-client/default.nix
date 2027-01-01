{
  pkgs,
  src,
  vars,
  ...
}:
let
  utils = import ../utils.nix;
in
{
  imports = [ ../openvpn ];

  out =
    utils.runCommandPost "openvpn-client"
      {
        inherit pkgs src;
        nativeBuildInputs = [
          pkgs.gnupg
          pkgs.sequoia-chameleon-gnupg
        ];
      }
      ''
        DIR="$out/etc/local/credentials"
        mkdir -p -- "$DIR"

        REMOTES="$(${vars.shell.decryptFacts} | sed -n 's/^SEC_OPENVPN_REMOTES=//p' | tail -n 1)"
        IFS=, read -ra ENTRIES <<< "$REMOTES"
        set -o noclobber

        for I in "''${!ENTRIES[@]}"; do
          ENTRY="''${ENTRIES[I]##+([[:space:]])}"
          IFACE="''${ENTRY%%[.@]*}"

          printf -- 'm5_argn([%d], m5_assert([SEC_OPENVPN_REMOTES]))\n' "$((I + 1))" > "$DIR/$IFACE.m4.openvpn-client"
        done
      '';

  tracks = [
    {
      unit = "1-ovpn-client@";
      nixValues = [ pkgs.openvpn ];
      replace = true;
    }
    {
      unit = "1-ovpn-client@";
      patterns = [ "etc/local/credentials/([^/]+)[.]ovpn[.]age[.]hash" ];
    }
    {
      unit = "2-ovpn-client@";
      patterns = [
        "lib/libexec/openvpn-client/.*[.]sh"
        "etc/local/openvpn-client/@[.]network"
        "etc/local/openvpn/common[.]ovpn"
        "etc/local/openvpn/common-client[.]ovpn"
        "etc/local/openvpn/mtls-client[.]ovpn"
        "etc/local/mtls/intermediate[.]crt"
        "etc/local/credentials/mtls[.]pem[.]age[.]hash"
        "etc/local/credentials/tls-crypt-v1-server[.]key[.]age[.]hash"
      ];
      nixValues = [ pkgs.openvpn ];
      replace = true;
    }
    {
      unit = "2-ovpn-client@";
      patterns = [ "etc/local/credentials/([^/]+)[.]openvpn-client[.]age[.]hash" ];
    }
  ];
}
