{ pkgs, ... }:
{
  packages = [
    (pkgs.cloudflare-warp.override { headless = true; })
    pkgs.curl
    pkgs.lsof
  ];

  nixos.nixpkgs.config.allowUnfreePredicate = pkg: (pkg.pname or "") == "cloudflare-warp-headless";
}
