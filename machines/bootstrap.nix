{ config, ... }:
let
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
  system.stateVersion = "26.11";
  boot.loader = {
    systemd-boot.enable = true;
    efi.canTouchEfiVariables = true;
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

  systemd.services.bootstrap-hardware = {
    wantedBy = [ "multi-user.target" ];
    before = [ "sshd.service" ];
    unitConfig.ConditionPathExists = "!/etc/nixos/hardware-configuration.nix";
    serviceConfig.Type = "oneshot";
    script = ''
      set -Eeuo pipefail
      shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

      ${config.system.build.nixos-generate-config}/bin/nixos-generate-config --show-hardware-config > /etc/nixos/hardware-configuration.nix
    '';
  };

  disko.devices.disk.main = {
    type = "disk";
    content = {
      type = "gpt";
      inherit partitions;
    };
  };
}
