import ../../libexec/building.nix {
  src = ./.;
  packages = [
    ../../packages/nfs-client
  ];
}
