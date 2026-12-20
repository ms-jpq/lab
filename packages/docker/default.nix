{ src, ... }:
{
  nixos = {
    virtualisation.docker = {
      enable = true;
      daemon.settings = builtins.fromJSON (builtins.readFile (src + "/etc/local/docker/daemon.json"));
    };
  };
}
