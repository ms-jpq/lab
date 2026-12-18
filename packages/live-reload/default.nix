{ pkgs, ... }:
{
  packages = with pkgs; [
    bash
    coreutils
    diffutils
    findutils
  ];
}
