{ pkgs, ... }:
{
  tracks = [
    {
      unit = "systemd-sysctl";
      patterns = [ "lib/sysctl[.]d/.*[.]conf" ];
    }
  ];

  nixos = {
    environment.systemPackages = with pkgs; [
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
      libossp_uuid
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
    systemd.packages = with pkgs; [ util-linux ];
  };
}
