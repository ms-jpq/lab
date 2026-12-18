{ ... }:
{
  packages = [ ];

  nixos.systemd.services.nginx.reloadTriggers = [ ./etc/local/nginx ];
}
