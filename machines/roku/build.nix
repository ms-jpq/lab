import ../../libexec/building.nix {
  src = ./.;
  layers = [
    ../../layers/_
    ../../layers/nix
    ../../layers/share
    ../../layers/telemetry
  ];
  packages = [
    ../../packages/rclone-mnt
  ];
}
