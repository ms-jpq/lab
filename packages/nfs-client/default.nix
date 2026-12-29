{ ... }:
{
  imports = [ ../tlshd ];

  nixos.boot.supportedFilesystems = [ "nfs" ];
}
