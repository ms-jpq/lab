{ pkgs, ... }:
{
  packages = with pkgs; [
    bash
    coreutils
    gnused
    gojq
    m4
    moreutils
    python3Packages.rtslib-fb
    targetcli-fb
  ];

  nixos = {
    services.target.enable = true;
    environment.etc."target/saveconfig.json".enable = false;
  };
}
