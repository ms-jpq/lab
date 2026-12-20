{ ... }:
let
  d = import ../disking.nix { };
in
{
  imports = [ (d.bootstrap "/dev/disk/by-id/nvme-WD_BLACK_SN770_500GB_223821805689") ];
}
