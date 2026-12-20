{ ... }:
let
  d = import ../disking.nix { };
in
{
  imports = [ (d.bootstrap "/dev/disk/by-id/scsi-SATA_FORESEE_128GB_SS_K25263J022235") ];
}
