{ pkgs, ... }:
{
  packages = [ pkgs.apacheHttpd ];

  nixos.systemd.services.nginx.reloadTriggers = [ ./etc/local/nginx ];
}
