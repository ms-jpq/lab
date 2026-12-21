{ pkgs, tracks, ... }:
{
  imports = [
    ../btrfs
    ../dnsmasq
    ../nixos-guest
    ../vnet
  ];

  nixos = {
    boot.kernelModules = [ "vhost_vsock" ];
    environment.systemPackages = with pkgs; [ nftables ];

    environment.etc.nspawn.source = "/etc/local/nspawn/container.d";
    systemd.services = pkgs.lib.mkMerge [
      { "systemd-nspawn@".aliases = [ "2-nspawnd@.service" ]; }
      (tracks [
        {
          unit = "systemd-nspawn@";
          pattern = "etc/local/nspawn/conf[.]d/.*[.]nspawn";
        }
      ])
    ];
  };
}
