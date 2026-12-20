{ pkgs, ... }:
{
  nixos.environment.systemPackages = with pkgs; [
    certbot
  ];
}
