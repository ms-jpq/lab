{
  config,
  pkgs,
  packageNames,
  ...
}:
let
  common = {
    nix.daemon.enable = false;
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
      networking.useHostResolvConf = false;
    }
  ];
  vm = pkgs.nixos [
    common
    ({ modulesPath, ... }: {
      imports = [ "${modulesPath}/profiles/qemu-guest.nix" ];
      boot.loader.grub.enable = false;
      boot.initrd.kernelModules = [
        "qemu_fw_cfg"
        "vmw_vsock_virtio_transport"
      ];
      fileSystems = {
        "/" = {
          device = "/dev/disk/by-label/nixos";
          fsType = "ext4";
          autoResize = true;
        };
        "/nix/store" = {
          device = "virtfs0";
          fsType = "virtiofs";
          options = [ "ro" ];
          neededForBoot = true;
        };
      };
      services.cloud-init.enable = true;
      environment.variables.NIX_REMOTE = "unix:///run/nix-host.sock";
      systemd = {
        sockets.nix-host = {
          wantedBy = [ "sockets.target" ];
          socketConfig.ListenStream = "/run/nix-host.sock";
        };
        services.nix-host.serviceConfig = {
          DynamicUser = true;
          ExecStart = "${pkgs.socat}/bin/socat ACCEPT-FD:3,fork VSOCK-CONNECT:2:0";
        };
      };
    })
  ];
  image = pkgs.runCommand "vm.raw" { nativeBuildInputs = [ pkgs.e2fsprogs.bin ]; } ''
    set -Eeuo pipefail
    shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

    mkdir -p -- nix/store nix/var/nix/profiles
    ln -sTnf -- ${vm.config.system.build.toplevel} nix/var/nix/profiles/system
    tar --create --owner=0 --group=0 --mtime=@1 -- nix | mkfs.ext4 -L nixos -b 4096 -d - "$out" 16M
  '';
  qemu = builtins.elem "qemu" packageNames;
  files = {
    "share/nixos-guest/container" = container.config.system.build.toplevel;
  }
  // pkgs.lib.optionalAttrs qemu {
    "share/nixos-guest/vm" = vm.config.system.build.toplevel;
    "share/nixos-guest/vm.raw" = image;
    "share/nixos-guest/initrd" = "${vm.initialRamdisk}/initrd";
    "share/nixos-guest/kernel" = "${vm.kernel}/${vm.config.system.boot.loader.kernelFile}";
  };
in
{
  nixos.environment.systemPackages = [
    (pkgs.linkFarm "nixos-guest" files)
  ]
  ++ pkgs.lib.optional qemu vm.kernel;

  nixos.environment.pathsToLink = [ "/share/nixos-guest" ];
}
