{ pkgs, ... }:
{
  imports = [
    ../../packages/_
    ../../packages/gh-mirror
    ../../packages/journal-remote
    ../../packages/media-player
    ../../packages/media-user
    ../../packages/openvpn-client
    ../../packages/postgresql
    ../../packages/qbittorrent
    ../../packages/service-monitor
    ../../packages/ssh-fwd
    ../../packages/telemetry-collector
    ../../packages/versitygw
    ../../packages/vnet
    ../../packages/wireguard-server
    ../../packages/zfs
  ];

  bootstrap = {
    disko.devices.disk.main.device = "/dev/disk/by-id/nvme-Patriot_M.2_P310_240GB_P310DCBA25120591886";
  };

  nixos = {
    boot = {
      kernelParams = [ "intel_iommu=on" ];
      zfs = {
        extraPools = [
          "black"
          "gold"
          "green"
          "red"
        ];
        requestEncryptionCredentials = false;
      };
    };
    environment.systemPackages = with pkgs; [
      figlet
      intel-media-driver
      rclone
      wireguard-tools
      yt-dlp
    ];
  };
}
