{ pkgs, ... }:
{
  imports = [
    ../btrfs
    ../dnsmasq
    ../nixos-guest
    ../vnet
  ];

  tracks = [
    {
      unit = "2-fs-alloc-nspawn@";
      patterns = [ "bin/fs-alloc[.]sh" ];
      replace = true;
    }
    {
      unit = "2-pre-nspawn@";
      patterns = [ "lib/libexec/nspawn/systemd-pre-nspawn[.]sh" ];
      replace = true;
    }
    {
      unit = "systemd-nspawn@";
      patterns = [
        "etc/local/nspawn/conf[.]d/.*[.]nspawn"
        "etc/local/nspawn/host0[.]network"
        "etc/local/nspawn/macvlan[.]network"
        "lib/libexec/nspawn/systemd-nspawn@[.]sh"
        "lib/libexec/vnet/ip64alloc[.]sh"
      ];
      replace = true;
    }
    {
      unit = "systemd-nspawn@";
      patterns = [ "etc/local/default/([^/]+)[.]nspawn[.]env" ];
    }
  ];

  nixos = {
    boot.kernelModules = [ "vhost_vsock" ];
    environment = {
      systemPackages = with pkgs; [ nftables ];

      etc.nspawn.source = "/etc/local/nspawn/container.d";
    };
    systemd.services."systemd-nspawn@".aliases = [ "2-nspawnd@.service" ];
  };
}
