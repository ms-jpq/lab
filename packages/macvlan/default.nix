{ ... }:
{
  nixos.boot.kernelModules = [ "vhost_net" ];
}
