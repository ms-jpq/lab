{ pkgs, ... }:
{
  imports = [ ../powerdns ];

  nixos = {
    environment.systemPackages = with pkgs; [
      nftables
      python3
    ];

    systemd.network.enable = true;
    environment.etc.netns.source = "/run/local/netns";
  };
}
