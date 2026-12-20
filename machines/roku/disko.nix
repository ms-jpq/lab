{ ... }:
let
  d = import ../disking.nix { };
in
{
  imports = [ (d.bootstrap "/dev/disk/by-id/REPLACE_WITH_ROKU_BOOT_DISK_ID") ];
}
