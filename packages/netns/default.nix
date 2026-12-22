{ pkgs, ... }:
{
  imports = [ ../nginx ];
  nixos.environment.systemPackages = [ pkgs.socat ];
}
