{ ... }:
{
  imports = [
    ../../layers/_
    ../../layers/gateway
    ../../layers/nix
    ../../layers/openvpn
    ../../layers/router
    ../../layers/telemetry
    ../../layers/wireguard
    ../../packages/ddclient
    ../../packages/vb
  ];
}
