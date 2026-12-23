{ pkgs, ... }:
{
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
        "etc/local/k3s/resolv[.]conf"
        "lib/libexec/k3s/down[.]nft"
      ];
      nixValues = [ pkgs.nftables ];
      replace = true;
    }
  ];

  nixos = {
    environment.systemPackages = with pkgs; [
      k9s
      nftables
    ];

    services.k3s.enable = true;
  };
}
