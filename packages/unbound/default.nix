{ pkgs, track, ... }:
{
  packages = [ ];

  nixos = {
    services.unbound = {
      enable = true;
      resolveLocalQueries = false;
    };
    environment.etc."unbound/unbound.conf".source = pkgs.lib.mkForce ./etc/local/unbound/unbound.conf;
    systemd.services.unbound.reloadTriggers = track { pattern = "etc/local/unbound/.*"; };
  };
}
