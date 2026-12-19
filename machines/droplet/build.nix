{ ... }:
{
  packages = [
    ../../layers/_
    ../../layers/btrfs
    ../../layers/gateway
    ../../layers/k3s
    ../../layers/mail
    ../../layers/nix
    ../../layers/telemetry
    ../../layers/wireguard
    ../../layers/xray
    ../../packages/docker
    ../../packages/vb
  ];
}
