{ pkgs, ... }:
{
  packages = [ ];

  nixos =
    { config, ... }:
    let
      common = {
        system.stateVersion = config.system.nixos.release;
        users.users.root.openssh.authorizedKeys = config.users.users.root.openssh.authorizedKeys;
      };
      guest = pkgs.nixos [
        ./guest.nix
        common
      ];
      container = pkgs.nixos [
        common
        {
          boot.isNspawnContainer = true;
          networking = {
            hostName = "";
            useDHCP = false;
            useNetworkd = true;
            useHostResolvConf = false;
          };
          services.openssh.enable = true;
          services.resolved.enable = true;
        }
      ];
    in
    {
      environment.etc = {
        "local/nixos-guest/container".source = container.config.system.build.toplevel;
      }
      // pkgs.lib.optionalAttrs (builtins.pathExists ../qemu) {
        "local/nixos-guest/disk.raw".source = "${guest.image}/${guest.config.image.fileName}";
        "local/nixos-guest/kernel".source = "${guest.kernel}/${guest.config.system.boot.loader.kernelFile}";
        "local/nixos-guest/initrd".source = "${guest.initialRamdisk}/initrd";
      };
    };
}
