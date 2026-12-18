{ pkgs, ... }:
{
  packages = [ ];

  nixos =
    { config, ... }:
    let
      guest = pkgs.nixos [
        ./guest.nix
        {
          system.stateVersion = config.system.nixos.release;
          users.users.root.openssh.authorizedKeys = config.users.users.root.openssh.authorizedKeys;
        }
      ];
    in
    {
      environment.etc = {
        "local/nixos-guest/disk.raw".source = "${guest.image}/${guest.config.image.fileName}";
        "local/nixos-guest/kernel".source = "${guest.kernel}/${guest.config.system.boot.loader.kernelFile}";
        "local/nixos-guest/initrd".source = "${guest.initialRamdisk}/initrd";
      };
    };
}
