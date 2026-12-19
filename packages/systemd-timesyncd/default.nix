{ tracks, ... }:
{
  packages = [ ];
  nixos = { lib, ... }: {
    services.timesyncd.enable = lib.mkOverride 40 true;
    systemd.services = tracks [
      {
        pattern = "etc/systemd/timesyncd[.]conf[.]d/.*";
      }
    ];
  };
}
