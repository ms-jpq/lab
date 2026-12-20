{ }:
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
  bootstrap = device: {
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

    disko.devices.disk.main = {
      type = "disk";
      inherit device;
      content = {
        type = "gpt";
        inherit partitions;
      };
    };
  };
}
