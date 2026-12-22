{ pkgs, ... }:
{
  nixos = {
    environment.systemPackages = [ pkgs.squid ];
    services.squid.enable = true;
  };
}
