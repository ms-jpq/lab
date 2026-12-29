{ pkgs, ... }:
{
  imports = [
    ../nginx
    ../wireguard-peer
  ];

  tracks = [
    {
      nixValues = [ pkgs.qbittorrent-nox ];
      replace = true;
    }
  ];

  nixos = {
    services.qbittorrent.enable = true;
    environment.systemPackages = [
      pkgs.crudini
      pkgs.qbittorrent-nox
    ];
  };
}
