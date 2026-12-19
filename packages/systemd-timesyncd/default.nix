{ trackEtc, ... }:
{
  packages = [ ];
  nixos = { lib, ... }: {
    services.timesyncd.enable = lib.mkOverride 40 true;
    systemd.services.systemd-timesyncd.restartTriggers = trackEtc {
      pattern = "systemd/timesyncd[.]conf[.]d/.*";
    };
  };
}
