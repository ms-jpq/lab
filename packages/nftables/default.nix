{ pkgs, tracks, ... }:
{
  packages = with pkgs; [ nftables ];

  nixos = {
    networking.firewall.enable = false;
    systemd.services = tracks [
      {
        unit = "nftables@";
        pattern = "etc/local/nftables/([^/]+)[.]d/.*[.]nft";
      }
    ];
  };
}
