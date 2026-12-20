{ pkgs, ... }:
{
  nixos.environment.systemPackages = with pkgs; [
    ddclient
  ];
}
