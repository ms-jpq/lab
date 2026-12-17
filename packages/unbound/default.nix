{ ... }:
{
  packages = [ ];

  nixos = {
    services.unbound = {
      enable = true;
      resolveLocalQueries = false;
      localControlSocketPath = "/run/unbound/unbound.ctl";
      settings = {
        include = "/etc/local/unbound/unbound.conf";
        server.interface = [ ];
      };
    };
    systemd.services.unbound.restartTriggers = [ ./etc/local/unbound ];
  };
}
