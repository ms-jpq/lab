{ pkgs, ... }:
{
  imports = [
    ../nginx
    ../unix
  ];
  nixos.environment.systemPackages = [ pkgs.socat ];
  nixos.users.groups.netns-dns = { };
}
