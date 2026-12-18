{ pkgs, ... }:
{
  packages = with pkgs; [
    bash
    coreutils
  ];

  nixos.systemd.services.nginx.reloadTriggers = [ ./etc/local/nginx ];
}
