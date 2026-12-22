{ tracks, ... }:
{
  nixos = {
    networking.useNetworkd = true;
    systemd.services = tracks [
      {
        patterns = [ "etc/systemd/network/.*" ];
        reload = true;
      }
      {
        patterns = [ "etc/systemd/networkd[.]conf[.]d/.*" ];
      }
    ];
  };
}
