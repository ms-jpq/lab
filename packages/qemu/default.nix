{ pkgs, ... }:
{
  packages = with pkgs; [
    cdrkit
    qemu
    swtpm
    (linkFarm "qemu-shared" {
      "share/doc/qemu/examples/macvlan.env" = ../nspawn/share/doc/nspawn/examples/macvlan.env;
      "bin/microvmctl.sh" = ../nspawn/bin/nspawnctl.sh;
      "lib/systemd/system-generators/qemu.sh" = ../nspawn/lib/systemd/system-generators/nspawn.sh;
      "lib/systemd/system/2-fs-alloc-qemu@.service" =
        "${../nspawn/lib/systemd/system}/2-fs-alloc-nspawn@.service";
    })
  ];

  nixos = {
    boot.kernelModules = [ "vhost_vsock" ];
    environment = {
      pathsToLink = [ "/libexec" ];
      etc = {
        "local/qemu/firmware/uefi.fd".source = pkgs.OVMF.fd.mergedFirmware;
        "local/qemu/firmware/bios.bin".source = "${pkgs.qemu}/share/qemu/bios.bin";
      };
    };
    users = {
      users.swtpm = {
        isSystemUser = true;
        group = "swtpm";
      };
      groups.swtpm = { };
    };
    systemd.services.nginx.reloadTriggers = [ ./etc/local/nginx ];
  };
}
