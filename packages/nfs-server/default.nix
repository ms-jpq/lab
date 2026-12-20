{ pkgs, tracks, ... }:
{
  nixos = {
    environment.systemPackages = with pkgs; [
      nfs-utils
    ];
    systemd.packages = with pkgs; [ nfs-utils ];

    services.nfs.server.enable = true;
    systemd.services = tracks [
      {
        pattern = "etc/nfs[.]conf[.]d/.*";
      }
      {
        pattern = "etc/local/default/.*[.]nfs-server[.]env";
        reload = true;
      }
    ];
  };
}
