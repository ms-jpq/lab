{
  config,
  pkgs,
  packageNames,
  ...
}:
let
  passthru = {
    i18n = { inherit (config.i18n) defaultLocale extraLocales; };
    nix.settings.experimental-features = config.nix.settings.experimental-features;
    nixpkgs.flake.source = config.nixpkgs.flake.source;
    security.pki.certificateFiles = config.security.pki.certificateFiles;
    system.stateVersion = config.system.stateVersion;
    users.users.root.openssh.authorizedKeys = config.users.users.root.openssh.authorizedKeys;
  };
  common = { modulesPath, ... }: {
    imports = [
      "${modulesPath}/profiles/minimal.nix"
      passthru
    ];
    nix.daemon.enable = false;
    networking = {
      firewall.allowedUDPPorts = [ 5353 ];
      hostName = "";
      nftables.enable = true;
      useHostResolvConf = false;
      useNetworkd = true;
    };
    services = {
      openssh.enable = true;
      resolved.enable = true;
    };
    environment.etc = {
      "systemd/resolved.conf.d/0-override.conf".source =
        ../systemd-resolved/lib/systemd/resolved.conf.d/0-override.conf;
      "systemd/timesyncd.conf.d/0-override.conf".source =
        ../systemd-timesyncd/lib/systemd/timesyncd.conf.d/0-override.conf;
    };
  };
  container = pkgs.nixos [
    common
    { boot.isNspawnContainer = true; }
  ];
  vm = pkgs.nixos [
    common
    ({ modulesPath, ... }: {
      imports = [ "${modulesPath}/profiles/qemu-guest.nix" ];
      services.qemuGuest.enable = true;
      boot = {
        loader.grub.enable = false;
        initrd.kernelModules = [
          "qemu_fw_cfg"
          "vmw_vsock_virtio_transport"
        ];
      };
      environment.variables.NIX_REMOTE = "unix:///run/nix-host.sock";
      fileSystems = {
        "/" = {
          device = "/dev/disk/by-label/nixos";
          fsType = "ext4";
          autoResize = true;
        };
        "/nix/store" = {
          device = "mnt0";
          fsType = "virtiofs";
          options = [ "ro" ];
        };
      };
      systemd = {
        network.networks = {
          "99-ethernet-default-dhcp".networkConfig.MulticastDNS = "yes";
        };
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

  nspawn = {
    "share/nixos-guest/container" = pkgs.runCommand "nspawn-root" { } ''
      set -Eeuo pipefail
      shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

      mkdir -p -- "$out/sbin" "$out/usr/lib"
      ln -sT -- ${container.config.system.build.toplevel}/init "$out/sbin/init"
      cp -- ${container.config.environment.etc."os-release".source} "$out/usr/lib/os-release"
    '';
  };
  qemu = {
    "share/nixos-guest/initrd" = "${vm.initialRamdisk}/initrd";
    "share/nixos-guest/kernel" = "${vm.kernel}/${vm.config.system.boot.loader.kernelFile}";
    "share/nixos-guest/vm/nix/var/nix/profiles/system" = vm.config.system.build.toplevel;
  };

  files = nspawn // pkgs.lib.optionalAttrs hasQemu qemu;
in
{
  nixos.environment = {
    systemPackages = [
      (pkgs.linkFarm "nixos-guest" files)
    ]
    ++ pkgs.lib.optional hasQemu vm.kernel;

    pathsToLink = [ "/share/nixos-guest" ];
  };
}
