{ pkgs, track, ... }:
let
  guests =
    template:
    {
      ${template}.restartTriggers = track { pattern = "etc/local/qemu/(cloud-init|libexec)/.*"; };
    }
    // track {
      inherit template;
      pattern = "etc/local/default/([^/]+)[.]qemu[.]env";
    };
in
{
  packages = with pkgs; [
    cdrkit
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
    systemd.services = guests "2-qemu-microvm@" // guests "2-qemu-q35@";
  };
}
