{ tracks, ... }:
{
  packages = [ ];

  nixos = {
    networking.useNetworkd = true;
    systemd.services = tracks [
      {
        pattern = "etc/systemd/network/.*";
        reload = true;
      }
      {
        pattern = "etc/systemd/networkd[.]conf[.]d/.*";
      }
    ];
  };
}
