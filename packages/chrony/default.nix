{ ... }:
{
  packages = [ ];

  nixos = { lib, ... }: {
    services = {
      chrony = {
        enable = true;
        extraFlags = [ "-x" ];
        enableRTCTrimming = false;
        extraConfig = "confdir /etc/local/chrony";
      };
    };
    systemd.services = {
      chronyd = {
        conflicts = lib.mkForce [ "ntpd.service" ];
        restartTriggers = [ ./etc/local/chrony ];
      };
    };
  };
}
