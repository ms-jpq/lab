{ pkgs, tracks, ... }:
{
  imports = [ ../powerdns ];

  nixos = {
    environment.systemPackages = with pkgs; [
      nftables
      python3
    ];

    systemd.network.enable = true;
    systemd.services = tracks [
      {
        unit = "1-ip-alloc@";
        pattern = "lib/libexec/vnet/ipalloc[.]sh|lib/libexec/vnet/ip4alloc[.]py|lib/libexec/vnet/ula48[.]sh|etc/local/default/[^/]+[.]ip-reserve[.]env";
        priority = pkgs.lib.mkForce;
      }
      {
        unit = "1-ip-alloc@";
        pattern = "etc/local/default/([^/]+)[.]ip[.]env";
      }
      {
        unit = "1-vnet@";
        pattern = "etc/local/vnet/@[.]network|etc/local/vnet/@[.]netdev|etc/local/vnet/@TUN[.]netdev|etc/local/vnet/@VLAN[.]netdev";
        priority = pkgs.lib.mkForce;
      }
      {
        unit = "1-vnet@";
        pattern = "etc/local/default/([^/]+)[.]vnet[.]env";
      }
      {
        unit = "1-tun@";
        pattern = "etc/local/vnet/@TUN[.]netdev";
        priority = pkgs.lib.mkForce;
      }
      {
        unit = "1-vtap@";
        pattern = "etc/local/vnet/@TAP[.]netdev|etc/local/vnet/@TAP[.]network";
        priority = pkgs.lib.mkForce;
      }
    ];
  };
}
