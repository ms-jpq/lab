{ track, ... }:
{
  packages = [ ];

  nixos = {
    networking.useNetworkd = true;
    systemd.services.systemd-networkd = {
      reloadTriggers = track { pattern = "etc/systemd/network/.*"; };
      restartTriggers = track { pattern = "etc/systemd/networkd[.]conf[.]d/.*"; };
    };
  };
}
