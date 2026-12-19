{ pkgs, track, ... }:
{
  packages = with pkgs; [
    rclone
  ];

  nixos = {
    programs.fuse.enable = true;
    systemd.services = track {
      template = "1-rclone-mnt@";
      pattern = "etc/local/default/([^/]+)[.]rclone-mnt[.]env";
    };
  };
}
