{ pkgs, ... }:
{
  packages = [ ];

  nixos.services.printing = {
    enable = true;
    drivers = with pkgs; [ brlaser ];
  };
}
