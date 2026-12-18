{ pkgs, ... }:
{
  packages = with pkgs; [
    fd
    fzf
    neovim
    ripgrep
    tmux
    yazi
  ];
}
