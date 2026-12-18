{ pkgs, ... }:
{
  packages = with pkgs; [
    nftables
    python3
    ruby
  ];

  nixos = {
    systemd.network.enable = true;
    environment.etc.netns.source = "/run/local/netns";
  };
}
