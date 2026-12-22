{ pkgs, ... }:
{
  imports = [
    ../age
    ../console
    ../fs
    ../interactive
    ../journald
    ../mtls
    ../nftables
    ../nginx
    ../nix
    ../node-exporter
    ../openssh
    ../sh
    ../systemd-networkd
    ../systemd-resolved
    ../systemd-timesyncd
    ../unix
  ];

  nixos.systemd.packages = [ (import ./sandbox.nix pkgs) ];
  nixos.systemd.sysusers.enable = true;
  # TODO: https://github.com/NixOS/nixpkgs/issues/449092
  nixos.systemd.services.systemd-hostnamed.stopIfChanged = false;
}
