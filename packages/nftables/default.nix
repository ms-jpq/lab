{ pkgs, ... }:
{
  tracks = [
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

  nixos = {
    environment.systemPackages = with pkgs; [ nftables ];

    networking.firewall.enable = false;
  };
}
