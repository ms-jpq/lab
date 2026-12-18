{ ... }:
{
  packages = [ ];

  nixos.services.tempo = {
    enable = true;
    configFile = "/usr/local/opt/tempo/conf.yml";
  };
}
