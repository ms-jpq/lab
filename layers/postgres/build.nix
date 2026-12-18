args@{ pkgs, facts }:
import ../../libexec/building.nix {
  inherit pkgs facts;
  src = ./.;
  layers = [ (import ../btrfs/build.nix args) ];
  packages = [
    ../../packages/postgresql
    ../../packages/pgbouncer
    ../../packages/local-certs
  ];
}
