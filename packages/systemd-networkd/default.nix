{ ... }:
{
  tracks = [
    {
      patterns = [ "etc/systemd/network/.*" ];
      reload = true;
    }
    {
      patterns = [ "etc/systemd/networkd[.]conf[.]d/.*" ];
    }
  ];

  nixos = {
    networking.useNetworkd = true;
  };
}
