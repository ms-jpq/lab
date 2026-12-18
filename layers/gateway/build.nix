{ pkgs, facts }:
import ../../libexec/building.nix {
  inherit pkgs facts;
  src = ./.;
  packages = [
    ../../packages/http-gateway
    ../../packages/certbot
    ../../packages/nginx
    ../../packages/nginx-extras
    ../../packages/local-certs
    ../../packages/cgi
  ];
}
