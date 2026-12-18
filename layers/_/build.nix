import ../../libexec/building.nix {
  src = ./.;
  layers = [ ../sh ];
  packages = [
    ../../packages/avahi
    ../../packages/cgi
    ../../packages/fs
    ../../packages/interactive
    ../../packages/journald
    ../../packages/local-certs
    ../../packages/nftables
    ../../packages/nginx
    ../../packages/nginx-extras
    ../../packages/node-exporter
    ../../packages/systemd-networkd
    ../../packages/systemd-resolved
    ../../packages/systemd-timesyncd
    ../../packages/ttyd
    ../../packages/unix
  ];
}
