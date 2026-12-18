import ../../libexec/building.nix {
  src = ./.;
  layers = [
    ../../layers/_
    ../../layers/nix
    ../../layers/nspawn
    ../../layers/qemu
    ../../layers/telemetry
    ../../layers/zfs
  ];
  packages = [
    ../../packages/llama-cpp
    ../../packages/nvidia
    ../../packages/vb
  ];
}
