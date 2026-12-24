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

  tracks = [
    {
      unit = "0-bing-wallpapers";
      replace = true;
    }
    {
      unit = "0-rclone-mirror";
      replace = true;
    }
    {
      unit = "6-cgi-yt\\x2ddl.sh@";
      replace = true;
    }
    {
      unit = "commit-downloads";
      replace = true;
    }
  ];

  bootstrap = {
    disko.devices.disk.main.device = "/dev/disk/by-id/nvme-Patriot_M.2_P310_240GB_P310DCBA25120591886";
  };

  nixos = {
    networking.interfaces.eno1.useDHCP = true;
    networking.interfaces.enp109s0.useDHCP = true;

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
