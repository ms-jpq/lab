{ pkgs, ... }:
{
  packages = with pkgs; [
    fd
    fzf
    iotop
    neovim
    ripgrep
    tmux
    yazi
  ];

  nixos.i18n.extraLocales = [ "zh_CN.UTF-8/UTF-8" ];
}
