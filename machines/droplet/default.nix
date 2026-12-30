{ ... }:
{
  imports = [
    ../../packages/_
    ../../packages/bastion
    ../../packages/btrfs
    ../../packages/cloudflare-warp
    ../../packages/flux
    ../../packages/http-gateway
    ../../packages/mail
    ../../packages/nfs-server
    ../../packages/openldap
    ../../packages/openvpn-server
    ../../packages/service-monitor
    ../../packages/socks
    ../../packages/vnet
    ../../packages/xray
  ];

  nixos = {
    users = {
      groups.k8s-socks = { };
      users.k8s-socks = {
        isSystemUser = true;
        group = "k8s-socks";
      };
    };

    boot.loader.systemd-boot.enable = false;
  };

  bootstrap = {
    boot.loader.systemd-boot.enable = false;
    disko.devices.disk.main = {
      device = "/dev/disk/by-id/scsi-0QEMU_QEMU_HARDDISK_drive-scsi0-0-0-0";
      content.partitions.BIOS = {
        type = "EF02";
        size = "1M";
      };
    };
  };
}
