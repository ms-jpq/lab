{ ... }:
{
  tracks = [
    {
      patterns = [ "etc/systemd/timesyncd[.]conf[.]d/.*" ];
    }
  ];

  nixos = { lib, ... }: {
    services.timesyncd.enable = lib.mkOverride 40 true;
  };
}
