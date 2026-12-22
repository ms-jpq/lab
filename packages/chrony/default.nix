{ src, ... }:
{
  tracks = [
    {
      unit = "chronyd";
      nixValues = [ (src + "/etc/local/chrony") ];
    }
  ];

  nixos = { lib, ... }: {
    services = {
      chrony = {
        enable = true;
        extraFlags = [ "-x" ];
        enableRTCTrimming = false;
        extraConfig = "confdir /etc/local/chrony";
      };
    };
    systemd.services.chronyd.conflicts = lib.mkForce [ "ntpd.service" ];
  };
}
