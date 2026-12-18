{ pkgs, ... }:
{
  packages = with pkgs; [ apacheHttpd ];

  nixos.systemd.services.nginx.reloadTriggers = [ ./etc/local/nginx ];
}
