{ ... }:
{
  packages = [
    ../../packages/vb
    ../../packages/docker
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
}
