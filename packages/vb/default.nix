{ pkgs, ... }:
{
  packages = with pkgs; [
    bash
    b3sum
    coreutils
    gawk
    gettext
    gnused
    ipcalc
    iproute2
    jq
    moreutils
    nftables
    parallel
    perl
    python3
    ruby
    socat
    util-linux
    bind.dnsutils
  ];

  nixos = {
    systemd.network.enable = true;
    environment.etc.netns.source = "/run/local/netns";
  };
}
