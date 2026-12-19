{ device, ... }:
let
  subvolumes =
    mountpoints:
    builtins.listToAttrs (
      map (mountpoint: {
        name = "@${mountpoint}";
        value = { inherit mountpoint; };
      }) mountpoints
    );
in
{
  disko.devices.disk.main = {
    type = "disk";
    inherit device;
    content = {
      type = "gpt";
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
    };
  };
}
