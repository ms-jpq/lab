{ ... }:
{
  packages = [
    ../../packages/llama-cpp
    ../../packages/nvidia
    ../../packages/vb
    ../../layers/_
    ../../layers/nix
    ../../layers/nspawn
    ../../layers/qemu
    ../../layers/telemetry
    ../../layers/zfs
  ];
}
