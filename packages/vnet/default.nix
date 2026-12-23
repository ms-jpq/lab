{
  config,
  pkgs,
  ...
}:
{
  imports = [ ../powerdns ];

  tracks = [
    {
      unit = "1-ip-alloc@";
      patterns = [
        "lib/libexec/vnet/ipalloc[.]sh"
        "lib/libexec/vnet/ip4alloc[.]py"
        "lib/libexec/vnet/ula48[.]sh"
        "etc/local/default/[^/]+[.]ip-reserve[.]env"
      ];
      replace = true;
    }
    {
      unit = "1-ip-alloc@";
      patterns = [ "etc/local/default/([^/]+)[.]ip[.]env" ];
      nixValues = config.systemd.services."1-ip-alloc@".restartTriggers;
      replace = true;
    }
    {
      unit = "1-vnet@";
      patterns = [
        "etc/local/vnet/@[.]network"
        "etc/local/vnet/@[.]netdev"
        "etc/local/vnet/@TUN[.]netdev"
        "etc/local/vnet/@VLAN[.]netdev"
      ];
      replace = true;
    }
    {
      unit = "1-vnet@";
      patterns = [ "etc/local/default/([^/]+)[.]vnet[.]env" ];
    }
    {
      unit = "1-tun@";
      patterns = [ "etc/local/vnet/@TUN[.]netdev" ];
      replace = true;
    }
    {
      unit = "1-vdummy@";
      patterns = [
        "etc/local/vnet/@DUMMY[.]netdev"
        "etc/local/vnet/@DUMMY[.]network"
      ];
      replace = true;
    }
    {
      unit = "1-vdummy@";
      patterns = [ "etc/local/default/([^/]+)[.]vdummy[.]env" ];
      replace = true;
    }
    {
      unit = "1-vtap@";
      patterns = [
        "etc/local/vnet/@TAP[.]netdev"
        "etc/local/vnet/@TAP[.]network"
      ];
      replace = true;
    }
  ];

  nixos = {
    environment.systemPackages = with pkgs; [
      nftables
      python3
    ];

    systemd.network.enable = true;
  };
}
