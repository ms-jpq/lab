import ../../libexec/building.nix {
  src = ./.;
  layers = [ ../btrfs ];
  packages = [
    ../../packages/zfs
    ../../packages/sanoid
  ];
}
