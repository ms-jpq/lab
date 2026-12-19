{ watch, ... }:
{
  packages = [ ];

  nixos = {
    systemd.services.systemd-journald.reloadTriggers = watch "systemd/journald[.]conf[.]d/.*";
    services.journald.gateway = {
      enable = true;
      merge = true;
    };
  };
}
