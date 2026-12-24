{ ... }:
{
  tracks = [
    {
      patterns = [ "lib/systemd/network/.*" ];
      reload = true;
    }
    {
      patterns = [ "lib/systemd/networkd[.]conf[.]d/.*" ];
    }
  ];

  nixos = {
    networking.useNetworkd = true;
  };
}
