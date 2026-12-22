{ pkgs, tracks, ... }:
{
  nixos = {
    environment.systemPackages = with pkgs; [ nftables ];

    networking.firewall.enable = false;
    systemd.services = tracks [
      {
        unit = "nftables@";
        nixValues = [ pkgs.nftables ];
        replace = true;
      }
      {
        unit = "nftables@";
        patterns = [ "etc/local/nftables/([^/]+)[.]d/.*[.]nft" ];
      }
    ];
  };
}
