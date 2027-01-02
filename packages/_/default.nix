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

  tracks = [
    {
      unit = "systemd-modules-load";
      patterns = [ "lib/modules-load[.]d/.*[.]conf" ];
    }
  ];

  nixos.systemd = {
    packages = [ (import ./sandbox.nix pkgs) ];
    sysusers.enable = true;
    # TODO: https://github.com/NixOS/nixpkgs/issues/449092
    services.systemd-hostnamed.stopIfChanged = false;
  };
}
