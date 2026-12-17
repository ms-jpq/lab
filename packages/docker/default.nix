{ pkgs, ... }:
{
  packages = [ pkgs.jq ];

  nixos = {
    virtualisation.docker = {
      enable = true;
      daemon.settings = builtins.fromJSON (builtins.readFile ./etc/local/docker/daemon.json);
    };
    systemd.services."0-docker-compose".enableDefaultPath = false;
  };
}
