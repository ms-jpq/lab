{ pkgs, tracks, ... }:
{
  nixos = {
    environment.systemPackages = with pkgs; [ nftables ];

    networking.firewall.enable = false;
    systemd.services = pkgs.lib.mkMerge [
      { "nftables@".restartTriggers = pkgs.lib.mkForce [ pkgs.nftables ]; }
      (tracks [
        {
          unit = "nftables@";
          pattern = "etc/local/nftables/([^/]+)[.]d/.*[.]nft";
        }
      ])
    ];
  };
}
