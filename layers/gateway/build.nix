import ../../libexec/building.nix {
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
