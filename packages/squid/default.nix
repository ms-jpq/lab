{ ... }:
{
  nixos.services.squid = {
    enable = true;
    validateConfig = false;
    configText = builtins.readFile ./squid.conf;
  };
}
