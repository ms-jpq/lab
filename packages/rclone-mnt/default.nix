{ pkgs, ... }:
{
  imports = [ ../media-user ];

  tracks = [
    {
      unit = "1-rclone-mnt@";
      patterns = [ "etc/local/default/([^/]+)[.]rclone-mnt[.]env" ];
    }
  ];

  nixos = {
    environment.systemPackages = with pkgs; [
      rclone
    ];

    programs.fuse = {
      enable = true;
      userAllowOther = true;
    };
  };
}
