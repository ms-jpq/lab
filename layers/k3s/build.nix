import ../../libexec/building.nix {
  src = ./.;
  packages = [
    ../../packages/k3s
  ];
}
