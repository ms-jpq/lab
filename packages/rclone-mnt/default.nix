{ pkgs, watch, ... }:
{
  packages = with pkgs; [
    rclone
  ];

  nixos = {
    programs.fuse.enable = true;
    systemd.services = watch {
      template = "1-rclone-mnt@";
      pattern = "local/default/([^/]+[.]rmount)[.]env";
    };
  };
}
