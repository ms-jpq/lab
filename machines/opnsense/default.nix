{ ... }:
{
  imports = [
    ../../packages/_
    ../../packages/ddclient
    ../../packages/http-gateway
    ../../packages/openvpn
    ../../packages/router
    ../../packages/service-monitor
    ../../packages/vb
    ../../packages/wireguard
  ];

  bootstrap = {
    disko.devices.disk.main.device = "/dev/disk/by-id/scsi-0ATA_FORESEE_128GB_SS_K44700J002408";
  };
}
