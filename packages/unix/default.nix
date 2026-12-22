{ pkgs, tracks, ... }:
{
  nixos.environment.systemPackages = with pkgs; [
    b3sum
    bash
    bind.dnsutils
    coreutils
    curl
    file
    findutils
    gawk
    gettext
    gnugrep
    gnused
    gnutar
    gojq
    ipcalc
    iproute2
    jq
    lsof
    m4
    moreutils
    ncurses
    netcat-openbsd
    openssh
    parallel
    perl
    rlwrap
    socat
    tree
    util-linux
    xz
  ];
  nixos.systemd.packages = with pkgs; [ util-linux ];
  nixos.systemd.services = tracks [
    {
      unit = "systemd-sysctl";
      patterns = [ "etc/sysctl[.]d/.*[.]conf" ];
    }
  ];
}
