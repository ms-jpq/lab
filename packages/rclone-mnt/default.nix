{ pkgs, tracks, ... }:
{
  packages = with pkgs; [
    rclone
  ];

  nixos = {
    programs.fuse.enable = true;
    systemd.services = tracks [
      {
        unit = "1-rclone-mnt@";
        pattern = "etc/local/default/([^/]+)[.]rclone-mnt[.]env";
      }
    ];
  };
}
