{ ... }:
let
  d = import ../disking.nix { };
in
{
  imports = [ (d.bootstrap "/dev/disk/by-id/scsi-0ATA_FORESEE_128GB_SS_K44700J002408") ];
}
