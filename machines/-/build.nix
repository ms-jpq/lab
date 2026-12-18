args@{ pkgs, facts }:
import ../../libexec/building.nix {
  inherit pkgs facts;
  src = ./.;
  layers = [
    (import ../../layers/_/build.nix args)
    (import ../../layers/nix/build.nix args)
    (import ../../layers/btrfs/build.nix args)
    (import ../../layers/ddns/build.nix args)
    (import ../../layers/gateway/build.nix args)
    (import ../../layers/journal/build.nix args)
    (import ../../layers/k3s/build.nix args)
    (import ../../layers/mail/build.nix args)
    (import ../../layers/media-player/build.nix args)
    (import ../../layers/nfs-client/build.nix args)
    (import ../../layers/nspawn/build.nix args)
    (import ../../layers/openvpn/build.nix args)
    (import ../../layers/postgres/build.nix args)
    (import ../../layers/qemu/build.nix args)
    (import ../../layers/router/build.nix args)
    (import ../../layers/share/build.nix args)
    (import ../../layers/telemetry/build.nix args)
    (import ../../layers/wireguard/build.nix args)
    (import ../../layers/wsl/build.nix args)
    (import ../../layers/zfs/build.nix args)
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
