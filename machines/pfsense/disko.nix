{ ... }:
let
  d = import ../../libexec/disking.nix { };
in
{
  imports = [ (d.bootstrap "/dev/disk/by-id/REPLACE_WITH_PFSENSE_BOOT_DISK_ID") ];
}
