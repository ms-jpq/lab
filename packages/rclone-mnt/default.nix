{ pkgs, trackEtc, ... }:
{
  packages = with pkgs; [
    rclone
  ];

  nixos = {
    programs.fuse.enable = true;
    systemd.services = trackEtc {
      template = "1-rclone-mnt@";
      pattern = "local/default/([^/]+[.]rmount)[.]env";
    };
  };
}
