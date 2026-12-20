{ ... }:
{
  imports = [
    ../../layers/_
    ../../layers/btrfs
    ../../layers/gateway
    ../../layers/k3s
    ../../layers/mail
    ../../layers/nix
    ../../layers/telemetry
    ../../layers/wireguard
    ../../packages/docker
    ../../packages/vb
    ../../packages/xray
  ];
}
