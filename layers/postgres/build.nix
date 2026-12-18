import ../../libexec/building.nix {
  src = ./.;
  layers = [ ../btrfs ];
  packages = [
    ../../packages/postgresql
    ../../packages/pgbouncer
    ../../packages/local-certs
  ];
}
