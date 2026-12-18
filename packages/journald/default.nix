{ ... }:
{
  packages = [ ];

  nixos = {
    services.journald.gateway = {
      enable = true;
      merge = true;
    };
  };
}
