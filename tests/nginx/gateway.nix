{
  pkgs,
  run,
  package,
  ...
}:
run "nginx-gateway"
  [ pkgs.nodejs pkgs.openssl (package ../../packages/nginx).nixos.services.nginx.package ]
  [
    ../../package.json
    ../../packages/nginx/etc/local/nginx
    ../../packages/http-gateway/etc/local/nginx
    ../../packages/openvpn-server/etc/local/nginx/njs/ssh_proxy.js
    ./gateway.test.ts
  ]
  ''
    node --test tests/nginx/*.test.ts
  ''
