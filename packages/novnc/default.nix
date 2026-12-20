{ pkgs, ... }:
{
  nixos.environment.systemPackages = with pkgs; [
    novnc
    python3Packages.websockify
  ];
  nixos.environment.pathsToLink = [ "/share/webapps/novnc" ];
}
