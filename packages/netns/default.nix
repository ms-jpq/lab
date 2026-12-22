{ pkgs, ... }:
{
  imports = [
    ../nginx
    ../unix
  ];
  nixos.environment.systemPackages = [ pkgs.socat ];
}
