{ ... }:
{
  imports = [
    ../../packages/_
    ../../packages/ddclient
    ../../packages/http-gateway
    ../../packages/openldap
    ../../packages/openvpn-client
    ../../packages/openvpn-server
    ../../packages/router
    ../../packages/service-monitor
    ../../packages/vnet
    # ../../packages/wireguard-server
  ];

  bootstrap = {
    disko.devices.disk.main.device = "/dev/disk/by-id/ata-FORESEE_128GB_SSD_K25263J022235";
  };
}
