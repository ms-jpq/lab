{ pkgs, ... }:
{
  nixos.environment.systemPackages = with pkgs; [ apacheHttpd ];
}
