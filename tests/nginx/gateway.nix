{
  pkgs,
  run,
  package,
  ...
}:
let
  authMap = pkgs.writeText "auth-map.nginx" (
    import ../../packages/http-gateway/auth-map.nix {
      inherit (pkgs) lib;
      machines = [
        "opnsense"
        "pfsense"
      ];
      rules = [
        {
          glob = "dogs.test/llama/*";
          group = "llama";
        }
        {
          glob = "llama.*/logs/*";
          group = "otlp";
        }
      ];
    }
  );
in
run "nginx-gateway"
  [ pkgs.nodejs pkgs.openssl pkgs.gnum4 (package ../../packages/nginx).nixos.services.nginx.package ]
  [
    ../../package.json
    ../../packages/nginx/etc/local/nginx
    ../../packages/openldap/etc/local/nginx/include/openldap.nginx
    ../../packages/http-gateway/etc/local/nginx
    ../../packages/http-gateway/etc/local/credentials/gateway.session.m4.js
    ../../machines/opnsense/etc/local/nginx/http.d/1-llama.nginx
    ../../machines/pfsense/etc/local/nginx/http.d/1-otlp.nginx
    ../../packages/mail/etc/local/nginx
    ../../packages/mail/etc/local/credentials/mail.domain.m4.js
    ../../packages/mail/etc/local/credentials/mail.m4.domain
    ../../packages/unix/lib/libexec/m4/prelude.m4
    ../../packages/openvpn-server/etc/local/nginx/njs/ssh_proxy.js
    ./gateway.test.ts
  ]
  ''
    AUTH_MAP=${authMap} node --test tests/nginx/*.test.ts
  ''
