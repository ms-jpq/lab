{ pkgs, tracks, ... }:
{
  packages = [ ];

  nixos = {
    services.unbound = {
      enable = true;
      resolveLocalQueries = false;
    };
    environment.etc."unbound/unbound.conf".source = pkgs.lib.mkForce ./etc/local/unbound/unbound.conf;
    systemd.services = tracks [
      {
        pattern = "etc/local/unbound/.*";
        reload = true;
      }
    ];
  };
}
