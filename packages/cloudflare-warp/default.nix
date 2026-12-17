{ pkgs, ... }:
{
  packages = [
    (pkgs.cloudflare-warp.override { headless = true; })
    pkgs.curl
    pkgs.lsof
  ];

  nixos.nixpkgs.config.allowUnfreePackages = [ "cloudflare-warp-headless" ];
}
