{ pkgs, ... }:
let
  tools = with pkgs; [
    (cloudflare-warp.override { headless = true; })
  ];
in
{
  nixos = {
    environment.systemPackages = tools;
    systemd.packages = tools;
    nixpkgs.config.allowUnfreePackages = [ "cloudflare-warp-headless" ];
  };
}
