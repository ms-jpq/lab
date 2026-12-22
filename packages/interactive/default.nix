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
}
