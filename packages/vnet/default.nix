{ pkgs, ... }:
{
  imports = [ ../powerdns ];

  nixos = {
    environment.systemPackages = with pkgs; [
      nftables
      python3
    ];

    systemd.network.enable = true;
  };
}
