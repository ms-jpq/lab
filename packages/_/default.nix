{ ... }:
{
  imports = [
    ../age
    ../console
    ../fs
    ../interactive
    ../journald
    ../mtls
    ../nftables
    ../nix
    ../nginx
    ../node-exporter
    ../openssh
    ../sh
    ../systemd-networkd
    ../systemd-resolved
    ../systemd-timesyncd
    ../unix
  ];

  nixos.systemd.sysusers.enable = true;
}
