{ ... }:
{
  packages = [ ];

  nixos.services.loki = {
    enable = true;
    configFile = "/usr/local/opt/loki/conf.yml";
  };
}
