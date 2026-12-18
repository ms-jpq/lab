{ pkgs, facts }:
import ../../libexec/building.nix {
  inherit pkgs facts;
  src = ./.;
  layers = [ (import ../sh/build.nix { inherit pkgs; }) ];
  packages = [
    ../../packages/automount
    ../../packages/avahi
    ../../packages/cgi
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
