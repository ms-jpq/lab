{ pkgs, ... }:
{
  packages = with pkgs; [
    bash
    coreutils
    gettext
    gnutar
    moreutils
    nftables
    tree
    util-linux
    xz
  ];

  nixos = {
    environment.pathsToLink = [ "/libexec" ];
    environment.etc.nspawn.source = "/etc/local/nspawn/container.d";
    systemd.services."systemd-nspawn@".aliases = [ "2-nspawnd@.service" ];
  };
}
