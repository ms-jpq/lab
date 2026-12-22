{ tracks, ... }:
{
  nixos = { lib, ... }: {
    services.timesyncd.enable = lib.mkOverride 40 true;
    systemd.services = tracks [
      {
        patterns = [ "etc/systemd/timesyncd[.]conf[.]d/.*" ];
      }
    ];
  };
}
