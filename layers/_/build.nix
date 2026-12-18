args@{ pkgs, facts }:
import ../../libexec/building.nix {
  inherit pkgs facts;
  src = ./.;
  layers = [ (import ../sh/build.nix args) ];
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
