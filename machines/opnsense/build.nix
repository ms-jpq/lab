import ../../libexec/building.nix {
  src = ./.;
  layers = [
    ../../layers/_
    ../../layers/nix
    ../../layers/ddns
    ../../layers/gateway
    ../../layers/openvpn
    ../../layers/router
    ../../layers/telemetry
    ../../layers/wireguard
  ];
  packages = [
    ../../packages/avahi
    ../../packages/vb
  ];
}
