{ pkgs, ... }:
{
  imports = [
    ../nginx
    ../unix
  ];
  tracks = [
    {
      unit = "1-vnet-link-";
      patterns = [ "etc/local/netns/@LINK[.]network" ];
      reload = true;
    }
  ];
  nixos = {
    systemd = {
      services."1-vnet-link-" = {
        overrideStrategy = "asDropin";
        enableDefaultPath = false;
      };
      network.enable = true;
    };
    environment.systemPackages = [ pkgs.socat ];
    users.groups.netns-dns = { };
  };
}
