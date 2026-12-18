{ pkgs, ... }:
{
  packages = with pkgs; [
    mtools
    qemu
    swtpm
    OVMF.fd
  ];

  nixos = {
    boot.kernelModules = [ "vhost_vsock" ];
    environment.pathsToLink = [
      "/libexec"
      "/FV"
    ];
    users = {
      users.swtpm = {
        isSystemUser = true;
        group = "swtpm";
      };
      groups.swtpm = { };
    };
    systemd.services.nginx.reloadTriggers = [ ./etc/local/nginx ];
  };
}
