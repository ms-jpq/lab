{ pkgs, ... }:
{
  tracks = [
    {
      unit = "0-microsocks@";
      nixValues = [ pkgs.microsocks ];
      replace = true;
    }
  ];

  nixos.environment.systemPackages = [ pkgs.microsocks ];
}
