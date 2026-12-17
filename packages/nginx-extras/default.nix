{ pkgs, ... }:
{
  packages = [ pkgs.apacheHttpd ];

  nixos.systemd.services."0-nginx".reloadTriggers = [ ./etc/local/nginx ];
}
