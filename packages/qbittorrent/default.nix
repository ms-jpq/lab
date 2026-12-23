{ pkgs, ... }:
{
  imports = [ ../netns ];

  tracks = [
    {
      nixValues = [ pkgs.qbittorrent-nox ];
      replace = true;
    }
    {
      unit = "1-wg-netns@";
      patterns = [ "lib/libexec/qbittorrent/wg[.]sh" ];
      nixValues = [ pkgs.wireguard-tools ];
      replace = true;
    }
    {
      unit = "1-wg-netns@";
      patterns = [
        "etc/local/default/([^/]+)[.]netns[.]env"
        "etc/local/default/([^/]+)[.]wgns[.]env"
      ];
    }
  ];

  nixos = {
    services.qbittorrent.enable = true;
    environment.systemPackages = with pkgs; [
      qbittorrent-nox
      wireguard-tools
    ];
    systemd.packages = [ pkgs.wireguard-tools ];
    boot.kernelModules = [ "wireguard" ];
  };
}
