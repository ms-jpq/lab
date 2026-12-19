{ trackEtc, ... }:
{
  packages = [ ];

  nixos = {
    networking.useNetworkd = true;
    systemd.services.systemd-networkd = {
      reloadTriggers = trackEtc { pattern = "systemd/network/.*"; };
      restartTriggers = trackEtc { pattern = "systemd/networkd[.]conf[.]d/.*"; };
    };
  };
}
