{ pkgs, tracks, ... }:
let
  guests =
    unit:
    tracks [
      {
        inherit unit;
        pattern = "etc/local/qemu/cloud-init/.*";
      }
      {
        inherit unit;
        pattern = "etc/local/qemu/libexec/.*";
      }
      {
        inherit unit;
        pattern = "etc/local/default/([^/]+)[.]qemu[.]env";
      }
    ];
in
{
  nixos = {
    environment.systemPackages = with pkgs; [
      cdrkit
      qemu
      swtpm
      OVMF.fd
    ];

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
