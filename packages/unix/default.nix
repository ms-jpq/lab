{ pkgs, tracks, ... }:
{
  packages = with pkgs; [
    (curl.override { openssl = openssl_oqs; })
    b3sum
    bash
    bind.dnsutils
    coreutils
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

  nixos.systemd.services = tracks [
    {
      unit = "systemd-sysctl";
      pattern = "etc/sysctl[.]d/.*[.]conf";
    }
  ];
}
