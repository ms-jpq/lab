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
      {
        unit = "1-ip-alloc@k3s";
        replace = true;
      }
      {
        patterns = [
          "etc/local/credentials/otel-collector[.]yml[.]age[.]hash"
          "etc/local/default/k3s[.]env"
          "etc/local/k3s/conf[.]yml"
          "etc/local/k3s/conf[.]yml[.]d/.*"
          "etc/local/k3s/manifests/.*"
          "lib/libexec/k3s/down[.]nft"
        ];
        nixValues = [ pkgs.nftables ];
        replace = true;
      }
    ];
  };
}
