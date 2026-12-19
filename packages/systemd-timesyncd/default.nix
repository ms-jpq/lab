{ watch, ... }:
{
  packages = [ ];
  nixos = { lib, ... }: {
    services.timesyncd.enable = lib.mkOverride 40 true;
    systemd.services.systemd-timesyncd.restartTriggers = watch "systemd/timesyncd[.]conf[.]d/.*";
  };
}
