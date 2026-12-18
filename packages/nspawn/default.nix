{ pkgs, ... }:
{
  packages = with pkgs; [
    nftables
  ];

  nixos = {
    environment.pathsToLink = [ "/libexec" ];
    environment.etc.nspawn.source = "/etc/local/nspawn/container.d";
    systemd.services."systemd-nspawn@".aliases = [ "2-nspawnd@.service" ];
  };
}
