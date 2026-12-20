{ pkgs, ... }:
{
  nixos = {
    environment.systemPackages = with pkgs; [
      nftables
      python3
      ruby
    ];

    systemd.network.enable = true;
    environment.etc.netns.source = "/run/local/netns";
  };
}
