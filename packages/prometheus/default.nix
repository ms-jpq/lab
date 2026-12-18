{ pkgs, ... }:
{
  packages = [ pkgs.prometheus ];

  nixos.services.prometheus = {
    enable = true;
    stateDir = "local/prometheus";
  };
}
