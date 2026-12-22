{ pkgs, tracks, ... }:
{
  imports = [ ../netns ];

  nixos.environment.systemPackages = with pkgs; [
    qbittorrent-nox
    wireguard-tools
  ];
  nixos.systemd.packages = with pkgs; [
    qbittorrent-nox
    wireguard-tools
  ];
  nixos.systemd.services = tracks [
    {
      unit = "qbittorrent-nox@";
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
  nixos.boot.kernelModules = [ "wireguard" ];
}
