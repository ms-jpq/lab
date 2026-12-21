{ ... }:
{
  imports = [
    ../../packages/_
    ../../packages/ddclient
    ../../packages/http-gateway
    # ../../packages/openvpn-server
    ../../packages/router
    ../../packages/service-monitor
    ../../packages/vb
    # ../../packages/wireguard-server
  ];

  bootstrap = {
    disko.devices.disk.main.device = "/dev/disk/by-id/scsi-SATA_FORESEE_128GB_SS_K25263J022235";
  };
}
