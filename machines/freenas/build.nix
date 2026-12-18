import ../../libexec/building.nix {
  src = ./.;
  layers = [
    ../../layers/_
    ../../layers/journal
    ../../layers/media-player
    ../../layers/nix
    ../../layers/postgres
    ../../layers/telemetry-collector
    ../../layers/telemetry
    ../../layers/wireguard
    ../../layers/zfs
  ];
  packages = [
    ../../packages/gh-mirror
    ../../packages/ssh-fwd
    ../../packages/vb
    ../../packages/qbittorrent
  ];
}
