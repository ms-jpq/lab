{ pkgs, tracks, ... }:
let
  manifests = ./etc/local/k3s/manifests;
in
{
  nixos = {
    environment.systemPackages = with pkgs; [
      k9s
      nftables
    ];

    services.k3s = {
      enable = true;
      manifests = builtins.mapAttrs (name: _: {
        target = "opt/${name}";
        source = manifests + "/${name}";
      }) (builtins.readDir manifests);
    };

    systemd.services = tracks [
      { pattern = "etc/local/credentials/otel-collector[.]yml[.]age[.]hash"; }
      {
        pattern = "etc/local/default/k3s[.]env";
      }
    ];
  };
}
