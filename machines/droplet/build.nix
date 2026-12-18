args@{ pkgs, facts }:
import ../../libexec/building.nix {
  inherit pkgs facts;
  src = ./.;
  layers = [
    (import ../../layers/_/build.nix args)
    (import ../../layers/nix/build.nix args)
    (import ../../layers/btrfs/build.nix args)
    (import ../../layers/gateway/build.nix args)
    (import ../../layers/k3s/build.nix args)
    (import ../../layers/mail/build.nix args)
    (import ../../layers/telemetry/build.nix args)
    (import ../../layers/wireguard/build.nix args)
    (import ../../layers/xray/build.nix args)
  ];
  packages = [
    ../../packages/vb
    ../../packages/docker
  ];
}
