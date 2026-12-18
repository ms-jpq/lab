{ pkgs, facts }:
import ../../libexec/building.nix {
  inherit pkgs facts;
  src = ./.;
  packages = [
    ../../packages/mail
    ../../packages/nginx
    ../../packages/nginx-extras
    ../../packages/local-certs
    ../../packages/cgi
  ];
}
