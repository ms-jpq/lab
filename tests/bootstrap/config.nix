{ pkgs, ... }:
let
  hardware = builtins.toFile "detected.nix" ''
    { lib, modulesPath, ... }:
    {
      imports = [ (modulesPath + "/profiles/qemu-guest.nix") ];
      boot.initrd.availableKernelModules = [ "virtio_blk" "ahci" "xhci_pci_prom21" "xhci_pci" ];
      networking.useDHCP = lib.mkDefault true;
      nixpkgs.hostPlatform = lib.mkDefault "${pkgs.stdenv.hostPlatform.system}";
    }
  '';
  inherit
    (import (pkgs.path + "/nixos/lib/eval-config.nix") {
      system = null;
      modules = [
        (pkgs.disko.src + "/module.nix")
        (import ../../machines/bootstrap.nix {
          stateVersion = "26.11";
          hardwareFile = hardware;
        })
        (import ../../machines/- { inherit pkgs; }).bootstrap
      ];
    })
    config
    ;
  inspect = pkgs.writeText "inspect.nix" ''
    let
      inherit (import ${pkgs.path}/nixos/lib/eval-config.nix {
        system = null;
        modules = [ /mnt/etc/nixos/hardware-configuration.nix ];
      }) config;
    in {
      inherit (config.boot.initrd) availableKernelModules;
      inherit (config.nixpkgs.hostPlatform) system;
      mounts = builtins.mapAttrs (_: fs: {
        inherit (fs) device fsType options;
      }) config.fileSystems;
    }
  '';
in
assert config.boot.loader.systemd-boot.enable && config.boot.loader.efi.canTouchEfiVariables;
assert config.boot.initrd.allowMissingModules;
assert builtins.elem "xhci_pci_prom21" config.boot.initrd.availableKernelModules;
assert builtins.elem "xhci_pci" config.boot.initrd.availableKernelModules;
assert config.networking.nftables.enable && !config.networking.firewall.enable;
assert config.services.openssh.enable;
assert !config.services.openssh.settings.PasswordAuthentication;
assert !config.services.openssh.settings.KbdInteractiveAuthentication;
{
  name = "bootstrap-config";
  requiredFeatures.kvm = false;
  nodes.machine = {
    virtualisation.emptyDiskImages = [ 6144 ];
    virtualisation.memorySize = 2048;
    boot.supportedFilesystems = [
      "btrfs"
      "vfat"
    ];
    environment.systemPackages = [ pkgs.nix ];
    systemd.tmpfiles.rules = builtins.filter (rule: rule == "f /.die") config.systemd.tmpfiles.rules;
    networking.firewall.enable = false;
    networking.nftables = {
      inherit (config.networking.nftables) enable flushRuleset ruleset;
    };
  };
  testScript = ''
    import json

    machine.wait_for_unit("multi-user.target")
    machine.succeed("test -f /.die")
    machine.wait_for_unit("nftables.service")
    machine.succeed("nft list chain inet user input_final | grep -F 'policy drop'")
    with subtest("partition and mount the empty secondary disk"):
        machine.succeed("test -b /dev/vdb", "${config.system.build.formatScript}", "${config.system.build.mountScript}")
        machine.succeed("test $(blockdev --getsize64 /dev/vdb1) = 4294967296")
    with subtest("the installed module works without Disko or the original hardware file"):
        machine.succeed("test $(stat -c %a /mnt/etc/nixos/hardware-configuration.nix) = 644")
        installed = json.loads(machine.succeed("nix-instantiate --eval --strict --json ${inspect}"))
        assert installed["system"] == "${pkgs.stdenv.hostPlatform.system}", installed
        assert "ahci" in installed["availableKernelModules"], installed
        assert "xhci_pci_prom21" in installed["availableKernelModules"], installed
        assert "xhci_pci" in installed["availableKernelModules"], installed
        mounts = installed["mounts"]
        assert mounts["/boot"]["fsType"] == "vfat"
        assert "umask=0077" in mounts["/boot"]["options"]
        for path in ["/", "/.snapshots", "/home", "/nix", "/root", "/var/cache", "/var/lib", "/var/log", "/var/tmp"]:
            fs = mounts[path]
            assert fs["fsType"] == "btrfs" and "subvol=@" + path in fs["options"], fs
        for path, fs in mounts.items():
            machine.succeed(f"findmnt --mountpoint /mnt{path} --source {fs['device']} --types {fs['fsType']}")
  '';
}
