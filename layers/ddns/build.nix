import ../../libexec/building.nix {
  src = ./.;
  packages = [
    ../../packages/ddclient
  ];
}
