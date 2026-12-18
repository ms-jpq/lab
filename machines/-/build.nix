import ../../libexec/building.nix {
  src = ./.;
  layers = [
    ../../layers/_
    ../../layers/nix
    ../../layers/btrfs
    ../../layers/ddns
    ../../layers/gateway
    ../../layers/journal
    ../../layers/k3s
    ../../layers/mail
    ../../layers/media-player
    ../../layers/nfs-client
    ../../layers/nspawn
    ../../layers/openvpn
    ../../layers/postgres
    ../../layers/qemu
    ../../layers/router
    ../../layers/share
    ../../layers/telemetry
    ../../layers/wireguard
    ../../layers/zfs
  ];
  packages = [
    ../../packages/avahi
    ../../packages/gh-mirror
    ../../packages/cups
    ../../packages/rclone-mnt
    ../../packages/ssh-fwd
    ../../packages/vb
    ../../packages/tvheadend
    ../../packages/xfs
  ];
}
