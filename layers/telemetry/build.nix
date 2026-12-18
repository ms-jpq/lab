import ../../libexec/building.nix {
  src = ./.;
  packages = [
    ../../packages/service-monitor
    ../../packages/node-exporter
  ];
}
