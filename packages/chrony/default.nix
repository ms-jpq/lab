{ src, tracks, ... }:
{
  nixos = { lib, ... }: {
    services = {
      chrony = {
        enable = true;
        extraFlags = [ "-x" ];
        enableRTCTrimming = false;
        extraConfig = "confdir /etc/local/chrony";
      };
    };
    systemd.services = lib.mkMerge [
      { chronyd.conflicts = lib.mkForce [ "ntpd.service" ]; }
      (tracks [
        {
          unit = "chronyd";
          nixValues = [ (src + "/etc/local/chrony") ];
        }
      ])
    ];
  };
}
