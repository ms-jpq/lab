{ ... }:
{
  packages = [ ];

  nixos.services.squid = {
    enable = true;
    validateConfig = false;
    configText = builtins.readFile ./etc/local/squid/squid.conf;
  };
}
