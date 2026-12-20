{ ... }:
let
  d = import ../disking.nix { };
in
{
  imports = [ (d.bootstrap "/dev/disk/by-id/nvme-Patriot_M.2_P310_240GB_P310DCBA25120591886") ];
}
