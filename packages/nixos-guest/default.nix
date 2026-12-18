{ pkgs, ... }:
{
  packages = [ ];

  nixos =
    { config, ... }:
    let
      common = {
        networking = {
          hostName = "";
          useNetworkd = true;
        };
        services.openssh.enable = true;
        system.stateVersion = config.system.nixos.release;
        users.users.root.openssh.authorizedKeys = config.users.users.root.openssh.authorizedKeys;
      };
      container = pkgs.nixos [
        common
        {
          boot.isNspawnContainer = true;
          networking.useHostResolvConf = false;
        }
      ];
      vm = pkgs.nixos [
        common
        ({ modulesPath, ... }: {
          imports = [
            "${modulesPath}/profiles/qemu-guest.nix"
            "${modulesPath}/virtualisation/disk-image.nix"
          ];
          image.format = "raw";
          boot.initrd.kernelModules = [ "vmw_vsock_virtio_transport" ];
          services.cloud-init.enable = true;
        })
      ];
      qemu = builtins.pathExists ../qemu;
      files = {
        "share/nixos-guest/container" = container.config.system.build.toplevel;
      }
      // pkgs.lib.optionalAttrs qemu {
        "share/nixos-guest/initrd" = "${vm.initialRamdisk}/initrd";
        "share/nixos-guest/kernel" = "${vm.kernel}/${vm.config.system.boot.loader.kernelFile}";
      }
      // pkgs.lib.optionalAttrs (qemu && !builtins.pathExists /.dockerenv) {
        "share/nixos-guest/vm.raw" = "${vm.image}/${vm.config.image.fileName}";
      };
    in
    {
      environment = {
        systemPackages = [ (pkgs.linkFarm "nixos-guest" files) ];
        pathsToLink = [ "/share/nixos-guest" ];
      };
    };
}
