{ pkgs, ... }:
{
  packages = with pkgs; [
    fuse-overlayfs
    podman
    slirp4netns
  ];
}
