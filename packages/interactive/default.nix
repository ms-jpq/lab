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
}
