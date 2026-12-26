{ hardwareFile }:
{
  config,
  lib,
  pkgs,
  ...
}:
let
  hardware = pkgs.writeText "hardware-configuration.nix" ''
    {
      imports = [
        (
          ${builtins.readFile hardwareFile}
        )
        ${lib.generators.toPretty { } config.disko.devices._config}
      ];
    }
  '';

  subvolumes =
    mountpoints:
    builtins.listToAttrs (
      map (mountpoint: {
        name = "@${mountpoint}";
        value = { inherit mountpoint; };
      }) mountpoints
    );
  partitions = {
    ESP = {
      type = "EF00";
      size = "4G";
      content = {
        type = "filesystem";
        format = "vfat";
        mountpoint = "/boot";
        mountOptions = [ "umask=0077" ];
        postMountHook = ''
          install -D -m 0644 -- ${hardware} ${config.disko.rootMountPoint}/etc/nixos/hardware-configuration.nix
        '';
      };
    };
    root = {
      size = "100%";
      content = {
        type = "btrfs";
        subvolumes = subvolumes [
          "/"
          "/.snapshots"
          "/home"
          "/nix"
          "/root"
          "/var/cache"
          "/var/lib"
          "/var/log"
          "/var/tmp"
        ];
      };
    };
  };
in
{
  imports = [ hardwareFile ];
  system.stateVersion = config.system.nixos.release;
  systemd.tmpfiles.rules = [ "f /.die" ];

  boot = {
    initrd.allowMissingModules = true;
    loader = {
      systemd-boot.enable = lib.mkDefault true;
      efi.canTouchEfiVariables = config.boot.loader.systemd-boot.enable;
    };
  };

  networking = {
    firewall.enable = false;
    nftables = {
      enable = true;
      flushRuleset = false;
      ruleset = ''include "${../packages/nftables/etc/local/nftables/base.d}/*.nft"'';
    };
  };

  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
    };
  };

  disko.devices.disk.main = {
    type = "disk";
    content = {
      type = "gpt";
      inherit partitions;
    };
  };
}
