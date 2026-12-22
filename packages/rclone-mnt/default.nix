{ pkgs, tracks, ... }:
{
  imports = [ ../media-user ];

  nixos = {
    environment.systemPackages = with pkgs; [
      rclone
    ];

    programs.fuse.enable = true;
    systemd.services = tracks [
      {
        unit = "1-rclone-mnt@";
        patterns = [ "etc/local/default/([^/]+)[.]rclone-mnt[.]env" ];
      }
    ];
  };
}
