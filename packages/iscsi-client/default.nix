{ ... }:
{
  packages = [ ];

  nixos = { config, lib, ... }: {
    services.openiscsi = {
      enable = true;
      name = lib.mkDefault "iqn.1949-08.arpa.home.iscsi:${config.networking.hostName}";
    };
  };
}
