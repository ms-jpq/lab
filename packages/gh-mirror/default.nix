{ pkgs, ... }:
{
  imports = [ ../media-user ];

  nixos.environment.systemPackages = [ pkgs.git ];
}
