{ pkgs, ... }:
{
  nixos.environment = {
    systemPackages = [ pkgs.novnc ];
    pathsToLink = [ "/share/webapps/novnc" ];
  };
}
