{ pkgs, ... }:
{
  packages = [
    (pkgs.cloudflare-warp.override { headless = true; })
  ];

  nixos.nixpkgs.config.allowUnfreePackages = [ "cloudflare-warp-headless" ];
}
