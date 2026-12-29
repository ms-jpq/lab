{ pkgs, ... }:
{
  imports = [
    ../netns
    ../wireguard-peer
  ];

  tracks = [
    {
      nixValues = [ pkgs.qbittorrent-nox ];
      replace = true;
    }
    {
      unit = "1-wg-peer@";
      patterns = [ "etc/local/default/([^/]+)[.]netns[.]env" ];
    }
  ];

  nixos = {
    services.qbittorrent.enable = true;
    systemd.services."1-wg-peer@".aliases = [ "1-wg-netns@.service" ];
    environment.systemPackages = [ pkgs.qbittorrent-nox ];
  };
}
