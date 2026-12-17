{ pkgs, ... }:
{
  packages = with pkgs; [
    bash
    coreutils
    gnused
    python3Packages.rtslib-fb
    targetcli-fb
  ];

  nixos.boot.kernelModules = [
    "configfs"
    "target_core_mod"
    "iscsi_target_mod"
  ];
}
