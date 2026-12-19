{ pkgs, trackEtc, ... }:
let
  guests =
    template:
    {
      ${template}.restartTriggers = trackEtc { pattern = "local/qemu/(cloud-init|libexec)/.*"; };
    }
    // trackEtc {
      inherit template;
      pattern = "local/default/([^/]+)[.]qemu[.]env";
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
