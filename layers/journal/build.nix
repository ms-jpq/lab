import ../../libexec/building.nix {
  src = ./.;
  packages = [
    ../../packages/journal-remote
  ];
}
