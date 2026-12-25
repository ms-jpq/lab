{ pkgs, ... }:
{
  imports = [ ../k3s ];

  nixos.environment.systemPackages = [ pkgs.fluxcd ];
}
