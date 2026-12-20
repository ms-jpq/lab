{ src, ... }:
{
  nixos.services.squid = {
    enable = true;
    validateConfig = false;
    configText = builtins.readFile (src + "/etc/local/squid/squid.conf");
  };
}
