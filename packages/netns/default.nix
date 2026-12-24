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
  nixos.systemd.services."1-vnet-link-" = {
    overrideStrategy = "asDropin";
    enableDefaultPath = false;
  };
  nixos.systemd.network.enable = true;
  nixos.environment.systemPackages = [ pkgs.socat ];
  nixos.users.groups.netns-dns = { };
}
