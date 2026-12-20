{ pkgs, ... }:
{
  nixos.environment.systemPackages = [ pkgs.age ];
}
