{ ... }:
{
  imports = [
    ../../layers/_
    ../../layers/journal
    ../../layers/nix
    ../../layers/postgres
    ../../layers/telemetry
    ../../layers/telemetry-collector
    ../../layers/wireguard
    ../../layers/zfs
    ../../packages/gh-mirror
    ../../packages/media-player
    ../../packages/qbittorrent
    ../../packages/ssh-fwd
    ../../packages/vb
  ];
}
