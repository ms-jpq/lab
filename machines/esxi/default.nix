{ ... }:
{
  imports = [
    ../../layers/_
    ../../layers/nix
    ../../layers/nspawn
    ../../layers/qemu
    ../../layers/share
    ../../layers/telemetry
    ../../layers/zfs
    ../../packages/vb
    ../../packages/vfio
  ];
}
