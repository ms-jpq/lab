{ pkgs, tracks, ... }:
{
  nixos = {
    environment.systemPackages = with pkgs; [ nftables ];

    networking.firewall.enable = false;
    systemd.services = tracks [
      {
        unit = "nftables@";
        pattern = "etc/local/nftables/([^/]+)[.]d/.*[.]nft";
      }
    ];
  };
}
