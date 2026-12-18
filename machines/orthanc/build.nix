args@{ pkgs, facts }:
import ../../libexec/building.nix {
  inherit pkgs facts;
  src = ./.;
  layers = [
    (import ../../layers/_/build.nix args)
    (import ../../layers/nix/build.nix args)
    (import ../../layers/nspawn/build.nix args)
    (import ../../layers/qemu/build.nix args)
    (import ../../layers/telemetry/build.nix args)
    (import ../../layers/zfs/build.nix args)
  ];
  packages = [
    ../../packages/llama-cpp
    ../../packages/nvidia
    ../../packages/vb
  ];
}
