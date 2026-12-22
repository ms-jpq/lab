{
  src,
  pkgs,
  tracks,
  ...
}:
{
  nixos = {
    services.unbound = {
      enable = true;
      resolveLocalQueries = false;
    };
    environment.etc."unbound/unbound.conf".source = pkgs.lib.mkForce (
      src + "/etc/local/unbound/unbound.conf"
    );
    systemd.services = tracks [
      {
        patterns = [ "etc/local/unbound/.*" ];
        reload = true;
      }
    ];
  };
}
