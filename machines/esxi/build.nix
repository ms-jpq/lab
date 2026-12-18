import ../../libexec/building.nix {
  src = ./.;
  layers = [
    ../../layers/_
    ../../layers/nix
    ../../layers/nspawn
    ../../layers/qemu
    ../../layers/share
    ../../layers/telemetry
    ../../layers/vfio
    ../../layers/zfs
  ];
  packages = [
    ../../packages/vb
  ];
}
