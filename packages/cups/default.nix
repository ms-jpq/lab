{ pkgs, ... }:
{
  packages = [ ];

  nixos.services.printing = {
    enable = true;
    drivers = [ pkgs.brlaser ];
  };
}
