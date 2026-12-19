{ pkgs, trackEtc, ... }:
{
  packages = with pkgs; [ nftables ];

  nixos = {
    environment.pathsToLink = [ "/libexec" ];
    environment.etc.nspawn.source = "/etc/local/nspawn/container.d";
    systemd.services."systemd-nspawn@" = {
      aliases = [ "2-nspawnd@.service" ];
      restartTriggers = trackEtc { pattern = "local/nspawn/conf[.]d/.*[.]nspawn"; };
    };
  };
}
