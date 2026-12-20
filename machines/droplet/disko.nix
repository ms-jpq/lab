{ ... }:
let
  d = import ../disking.nix { };
in
{
  imports = [ (d.bootstrap "/dev/disk/by-id/scsi-0QEMU_QEMU_HARDDISK_drive-scsi0-0-0-0") ];
}
