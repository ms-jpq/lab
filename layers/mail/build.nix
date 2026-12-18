import ../../libexec/building.nix {
  src = ./.;
  packages = [
    ../../packages/mail
    ../../packages/nginx
    ../../packages/nginx-extras
    ../../packages/local-certs
    ../../packages/cgi
  ];
}
