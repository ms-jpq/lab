import ../../libexec/building.nix {
  src = ./.;
  packages = [
    ../../packages/telemetry-collector
  ];
}
