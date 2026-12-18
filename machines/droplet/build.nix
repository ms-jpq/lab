import ../../libexec/building.nix {
  src = ./.;
  layers = [
    ../../layers/_
    ../../layers/nix
    ../../layers/btrfs
    ../../layers/gateway
    ../../layers/k3s
    ../../layers/mail
    ../../layers/telemetry
    ../../layers/wireguard
    ../../layers/xray
  ];
  packages = [
    ../../packages/vb
    ../../packages/docker
  ];
}
