{ pkgs, ... }:
{
  packages = with pkgs; [
    python3Packages.rtslib-fb
    targetcli-fb
  ];

  nixos = {
    services.target.enable = true;
    environment.etc."target/saveconfig.json".enable = false;
  };
}
