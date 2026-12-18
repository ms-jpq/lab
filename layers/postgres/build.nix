{ pkgs, facts }:
import ../../libexec/building.nix {
  inherit pkgs facts;
  src = ./.;
  layers = [ (import ../btrfs/build.nix { inherit pkgs facts; }) ];
  packages = [
    ../../packages/postgresql
    ../../packages/pgbouncer
    ../../packages/local-certs
  ];
}
