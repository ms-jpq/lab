{ pkgs, ... }:
let
  tools = with pkgs; [
    (cloudflare-warp.override { headless = true; })
  ];
in
{
  nixos.environment.systemPackages = tools;
  nixos.systemd.packages = tools;
  nixos.nixpkgs.config.allowUnfreePackages = [ "cloudflare-warp-headless" ];
}
