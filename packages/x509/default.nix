{ pkgs, ... }:
{
  nixos.environment.systemPackages = [ pkgs.openssl ];
}
