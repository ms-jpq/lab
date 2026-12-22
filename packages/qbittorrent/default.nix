{ pkgs, ... }:
let
  packages = with pkgs; [
    qbittorrent-nox
    wireguard-tools
  ];
in
{
  imports = [ ../netns ];

  tracks = [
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

  nixos.environment.systemPackages = packages;
  nixos.systemd.packages = packages;
  nixos.boot.kernelModules = [ "wireguard" ];
}
