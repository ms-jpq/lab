{ ... }:
{
  packages = [
    ../../packages/avahi
    ../../packages/vb
    ../../layers/_
    ../../layers/nix
    ../../layers/ddns
    ../../layers/gateway
    ../../layers/openvpn
    ../../layers/router
    ../../layers/telemetry
    ../../layers/wireguard
  ];
}
