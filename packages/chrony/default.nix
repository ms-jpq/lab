{ ... }:
{
  packages = [ ];

  nixos = {
    services.chrony = {
      enable = true;
      extraConfig = "confdir /etc/local/chrony";
    };
    systemd.services.chronyd.restartTriggers = [ ./etc/local/chrony ];
  };
}
