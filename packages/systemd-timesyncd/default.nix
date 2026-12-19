{ track, ... }:
{
  packages = [ ];
  nixos = { lib, ... }: {
    services.timesyncd.enable = lib.mkOverride 40 true;
    systemd.services.systemd-timesyncd.restartTriggers = track {
      pattern = "etc/systemd/timesyncd[.]conf[.]d/.*";
    };
  };
}
