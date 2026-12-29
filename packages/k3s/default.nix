{ pkgs, ... }:
let
  manifests = ./etc/local/k3s/manifests;
in
{
  imports = [
    ../socks
    ../vnet
  ];

  tracks = [
    {
      unit = "1-ip-alloc@k3s";
      replace = true;
    }
    {
      patterns = [
        "etc/local/default/k3s[.]env"
        "etc/local/k3s/conf[.]yml"
        "etc/local/k3s/conf[.]yml[.]d/.*"
        "etc/local/k3s/containerd/.*"
        "etc/local/k3s/manifests/.*"
        "etc/local/k3s/resolv[.]conf"
        "lib/libexec/k3s/down[.]nft"
      ];
      nixValues = [ pkgs.nftables ];
      replace = true;
    }
  ];

  nixos = {
    environment.systemPackages = with pkgs; [
      nftables
      (writeShellScriptBin "k9s" ''
        export -- K9S_SKIN="../../../..${pkgs.k9s}/share/k9s/skins/rose-pine-dawn"
        export -- LC_ALL=en_CA.UTF-8 KUBECONFIG="''${KUBECONFIG:-/etc/rancher/k3s/k3s.yaml}"
        exec -- ${k9s}/bin/k9s --logoless "$@"
      '')
    ];

    users = {
      groups.k8s-socks = { };
      users.k8s-socks = {
        isSystemUser = true;
        group = "k8s-socks";
      };
    };

    systemd.services.k3s = {
      name = pkgs.lib.mkForce "0-k3s.service";
      aliases = [ "k3s.service" ];
    };

    services.k3s = {
      enable = true;
      manifests = builtins.mapAttrs (name: _: {
        target = "opt/${name}";
        source = manifests + "/${name}";
      }) (builtins.readDir manifests);
    };
  };
}
