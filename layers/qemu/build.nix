import ../../libexec/building.nix {
  src = ./.;
  layers = [ ../nspawn ];
  packages = [
    ../../packages/qemu
    ../../packages/novnc
  ];
}
