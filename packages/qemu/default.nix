{ pkgs, ... }:
{
  packages = with pkgs; [
    cdrkit
    qemu
    swtpm
    OVMF.fd
    (linkFarm "qemu-shared" {
      "bin/fs-alloc.sh" = ../btrfs/bin/fs-alloc.sh;
      "bin/fs-dealloc.sh" = ../btrfs/bin/fs-dealloc.sh;
      "bin/microvmctl.sh" = ../nspawn/bin/nspawnctl.sh;
      "lib/systemd/system-generators/qemu.sh" = ../nspawn/lib/systemd/system-generators/nspawn.sh;
      "lib/systemd/system/2-fs-alloc-qemu@.service" =
        "${../nspawn/lib/systemd/system}/2-fs-alloc-nspawn@.service";
      "share/doc/qemu/examples/macvlan.env" = ../nspawn/share/doc/nspawn/examples/macvlan.env;
    })
  ];

  nixos = {
    boot.kernelModules = [ "vhost_vsock" ];
    environment.pathsToLink = [
      "/libexec"
      "/FV"
    ];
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
