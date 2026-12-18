args@{ pkgs, facts }:
import ../../libexec/building.nix {
  inherit pkgs facts;
  src = ./.;
  layers = [
    (import ../../layers/_/build.nix args)
    (import ../../layers/nix/build.nix args)
    (import ../../layers/ddns/build.nix args)
    (import ../../layers/gateway/build.nix args)
    (import ../../layers/openvpn/build.nix args)
    (import ../../layers/router/build.nix args)
    (import ../../layers/telemetry/build.nix args)
    (import ../../layers/wireguard/build.nix args)
  ];
  packages = [
    ../../packages/avahi
    ../../packages/vb
  ];
}
