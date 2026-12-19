{ trackEtc, ... }:
{
  packages = [ ];

  nixos = {
    systemd.services.systemd-journald.reloadTriggers = trackEtc {
      pattern = "systemd/journald[.]conf[.]d/.*";
    };
    services.journald.gateway = {
      enable = true;
      merge = true;
    };
  };
}
