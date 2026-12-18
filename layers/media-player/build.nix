import ../../libexec/building.nix {
  src = ./.;
  packages = [
    ../../packages/media-player
  ];
}
