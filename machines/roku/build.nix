args@{ pkgs, facts }:
import ../../libexec/building.nix {
  inherit pkgs facts;
  src = ./.;
  layers = [
    (import ../../layers/_/build.nix args)
    (import ../../layers/nix/build.nix args)
    (import ../../layers/share/build.nix args)
    (import ../../layers/telemetry/build.nix args)
  ];
  packages = [
    ../../packages/rclone-mnt
  ];
}
