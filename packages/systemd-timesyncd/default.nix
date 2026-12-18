{ ... }:
{
  packages = [ ];
  nixos = { lib, ... }: {
    services.timesyncd.enable = lib.mkOverride 40 true;
  };
}
