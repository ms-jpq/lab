{ pkgs, ... }:
{
  packages = with pkgs; [
    nftables
    (linkFarm "nspawn-fs-helpers" {
      "bin/fs-alloc.sh" = ../btrfs/bin/fs-alloc.sh;
      "bin/fs-dealloc.sh" = ../btrfs/bin/fs-dealloc.sh;
    })
  ];

  nixos = {
    environment.pathsToLink = [ "/libexec" ];
    environment.etc.nspawn.source = "/etc/local/nspawn/container.d";
    systemd.services."systemd-nspawn@".aliases = [ "2-nspawnd@.service" ];
  };
}
