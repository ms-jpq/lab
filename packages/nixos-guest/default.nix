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
      useHostResolvConf = false;
      useNetworkd = true;
    };
    services.openssh.enable = true;
    services.resolved.settings.Resolve.Cache = "no";
    system.stateVersion = config.system.stateVersion;
    users.users.root.openssh.authorizedKeys = config.users.users.root.openssh.authorizedKeys;
  };
  container = pkgs.nixos [
    common
    { boot.isNspawnContainer = true; }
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
      environment.variables.NIX_REMOTE = "unix:///run/nix-host.sock";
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
        };
      };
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
  hasQemu = builtins.elem "qemu" packageNames;

  image = pkgs.runCommand "vm" { } ''
    set -Eeuo pipefail
    shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

    mkdir -p -- "$out/nix/store" "$out/nix/var/nix/profiles"
    ln -sTnf -- ${vm.config.system.build.toplevel} "$out/nix/var/nix/profiles/system"
  '';

  nspawn = {
    "share/nixos-guest/container" = container.config.system.build.toplevel;
  };
  qemu = {
    "share/nixos-guest/vm" = image;
    "share/nixos-guest/initrd" = "${vm.initialRamdisk}/initrd";
    "share/nixos-guest/kernel" = "${vm.kernel}/${vm.config.system.boot.loader.kernelFile}";
  };

  files = nspawn // pkgs.lib.optionalAttrs hasQemu qemu;
in
{
  nixos.environment.systemPackages = [
    (pkgs.linkFarm "nixos-guest" files)
  ]
  ++ pkgs.lib.optional hasQemu vm.kernel;

  nixos.environment.pathsToLink = [ "/share/nixos-guest" ];
}
