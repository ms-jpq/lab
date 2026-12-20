{
  config,
  pkgs,
  packageNames,
  ...
}:
let
  common = {
    networking = {
      hostName = "";
      useNetworkd = true;
    };
    services.openssh.enable = true;
    system.stateVersion = config.system.stateVersion;
    users.users.root.openssh.authorizedKeys = config.users.users.root.openssh.authorizedKeys;
  };
  container = pkgs.nixos [
    common
    {
      boot.isNspawnContainer = true;
      nix.daemon.enable = false;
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
      boot.initrd.kernelModules = [
        "qemu_fw_cfg"
        "vmw_vsock_virtio_transport"
      ];
      services.cloud-init.enable = true;
    })
  ];
  qemu = builtins.elem "qemu" packageNames;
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
  nixos.environment.systemPackages = [
    (pkgs.linkFarm "nixos-guest" files)
  ]
  ++ pkgs.lib.optional qemu vm.kernel;

  nixos.environment.pathsToLink = [ "/share/nixos-guest" ];
}
