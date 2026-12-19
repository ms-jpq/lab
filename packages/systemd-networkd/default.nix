{ watch, ... }:
{
  packages = [ ];

  nixos = {
    networking.useNetworkd = true;
    systemd.services.systemd-networkd = {
      reloadTriggers = watch "systemd/network/.*";
      restartTriggers = watch "systemd/networkd[.]conf[.]d/.*";
    };
  };
}
