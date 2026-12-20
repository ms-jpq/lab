{ ... }:
let
  d = import ../disking.nix { };
in
{
  imports = [ (d.bootstrap "/dev/disk/by-id/nvme-WD_BLACK_SN770_2TB_234331802937") ];
}
