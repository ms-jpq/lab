args@{ pkgs, facts }:
import ../../libexec/building.nix {
  inherit pkgs facts;
  src = ./.;
  layers = [
    (import ../../layers/_/build.nix args)
    (import ../../layers/journal/build.nix args)
    (import ../../layers/media-player/build.nix args)
    (import ../../layers/nix/build.nix args)
    (import ../../layers/postgres/build.nix args)
    (import ../../layers/telemetry-collector/build.nix args)
    (import ../../layers/telemetry/build.nix args)
    (import ../../layers/wireguard/build.nix args)
    (import ../../layers/zfs/build.nix args)
  ];
  packages = [
    ../../packages/gh-mirror
    ../../packages/ssh-fwd
    ../../packages/vb
    ../../packages/qbittorrent
  ];
}
