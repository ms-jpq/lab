{ pkgs, ... }:
{
  nixos.environment.systemPackages = [ pkgs.novnc ];
  nixos.environment.pathsToLink = [ "/share/webapps/novnc" ];
}
