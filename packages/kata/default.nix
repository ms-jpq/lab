{ pkgs, ... }:
{
  imports = [ ../k3s ];

  nixos.environment = {
    systemPackages = [ pkgs.kata-runtime ];
    pathsToLink = [ "/share/defaults/kata-containers" ];
  };
}
