{ lib, ... }:
{
  nixpkgs.hostPlatform = "x86_64-linux";
  networking = {
    hostId = "12345678";
    hostName = lib.mkForce "lab";
  };
  fileSystems."/" = {
    device = "/dev/vda";
    fsType = "ext4";
  };
}
