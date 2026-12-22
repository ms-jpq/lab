{
  config,
  pkgs,
  ...
}:
let
  guests =
    suffix:
    let
      unit = "systemd-${suffix}@";
    in
    [
      {
        inherit unit;
        patterns = [
          "lib/libexec/qemu/systemd-vmspawn@[.]sh"
          "lib/libexec/shims/qemu"
          "lib/libexec/shims/qemu-kvm"
          "lib/libexec/qemu/nss[.]sh"
          "lib/libexec/vnet/ip64alloc[.]sh"
          "etc/local/qemu/dhcp[.]conf"
        ];
        nixValues = with pkgs; [
          qemu
          OVMF.fd
          swtpm
          virtiofsd
        ];
        replace = true;
      }
      {
        inherit unit;
        patterns = [ "etc/local/default/([^/]+)[.]${suffix}[.]env" ];
      }
    ];
in
{
  imports = [
    ../novnc
    ../nspawn
  ];

  tracks =
    guests "vmspawn"
    ++ guests "winspawn"
    ++ [
      {
        unit = "2-fs-alloc-qemu@";
        patterns = [ "bin/fs-alloc[.]sh" ];
        replace = true;
      }
      {
        unit = "2-pre-winspawn@";
        patterns = [ "lib/libexec/qemu/systemd-pre-vmspawn[.]sh" ];
        replace = true;
      }
      {
        unit = "2-pre-vmspawn@";
        patterns = [ "lib/libexec/qemu/systemd-pre-vmspawn[.]sh" ];
        nixValues = [ pkgs.e2fsprogs ];
        replace = true;
      }
      {
        unit = "2-nix-vsock";
        replace = true;
      }
    ];

  nixos = {
    environment.systemPackages = with pkgs; [
      e2fsprogs
      OVMF.fd
      qemu
      swtpm
      virtiofsd
      (runCommand "qemu-empty-disk" { } ''
        set -Eeuo pipefail
        shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

        mkdir -p -- "$out/share/qemu"
        truncate --size 1M -- "$out/share/qemu/empty.blk"
      '')
    ];

    environment.pathsToLink = [
      "/FV"
      "/share/qemu"
    ];
    systemd.additionalUpstreamSystemUnits = [ "systemd-vmspawn@.service" ];
    systemd.packages = [
      (pkgs.linkFarm "winspawn-units" {
        "lib/systemd/system/systemd-winspawn@.service" =
          "${config.systemd.package}/example/systemd/system/systemd-vmspawn@.service";
      })
    ];
  };
}
