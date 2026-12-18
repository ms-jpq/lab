{ modulesPath, ... }:
{
  imports = [
    "${modulesPath}/profiles/qemu-guest.nix"
    "${modulesPath}/virtualisation/disk-image.nix"
  ];

  image.format = "raw";

  networking.hostName = "";
  boot.initrd.kernelModules = [ "vmw_vsock_virtio_transport" ];
  services = {
    cloud-init.enable = true;
    openssh.enable = true;
  };
}
