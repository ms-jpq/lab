{ pkgs, ... }:
{
  nixos.environment.systemPackages = with pkgs; [
    bat
    bottom
    fd
    fzf
    gdu
    iotop
    mosh
    neovim
    ripgrep
    tmux
    yazi
  ];
  nixos.i18n.extraLocales = [ "zh_CN.UTF-8/UTF-8" ];
}
