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
        services = {
          openssh.enable = true;
          resolved.enable = true;
        };
        system.stateVersion = config.system.nixos.release;
        users.users.root.openssh.authorizedKeys = config.users.users.root.openssh.authorizedKeys;
      };
      container = pkgs.nixos [
        common
        {
          boot.isNspawnContainer = true;
          networking = {
            useDHCP = false;
            useHostResolvConf = false;
          };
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
          services = {
            cloud-init = {
              enable = true;
              network.enable = true;
            };
            timesyncd.enable = true;
          };
        })
      ];
      files = {
        "share/nixos-guest/container" = container.config.system.build.toplevel;
      }
      // pkgs.lib.optionalAttrs (builtins.pathExists ../qemu) {
        "share/nixos-guest/initrd" = "${vm.initialRamdisk}/initrd";
        "share/nixos-guest/kernel" = "${vm.kernel}/${vm.config.system.boot.loader.kernelFile}";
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
