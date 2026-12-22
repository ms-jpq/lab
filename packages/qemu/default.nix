{
  config,
  pkgs,
  tracks,
  ...
}:
let
  guests =
    suffix:
    let
      unit = "systemd-${suffix}@";
    in
    tracks [
      {
        inherit unit;
        patterns = [
          "lib/libexec/qemu/systemd-vmspawn@[.]sh"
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

  nixos = {
    environment.systemPackages = with pkgs; [
      e2fsprogs
      OVMF.fd
      qemu
      swtpm
      virtiofsd
    ];

    environment.pathsToLink = [
      "/FV"
      "/share/qemu/firmware"
    ];
    systemd.additionalUpstreamSystemUnits = [ "systemd-vmspawn@.service" ];
    systemd.packages = [
      (pkgs.linkFarm "winspawn-units" {
        "lib/systemd/system/systemd-winspawn@.service" =
          "${config.systemd.package}/example/systemd/system/systemd-vmspawn@.service";
      })
    ];
    systemd.services =
      guests "vmspawn"
      // guests "winspawn"
      // tracks [
        {
          unit = "2-fs-alloc-qemu@";
          patterns = [ "bin/fs-alloc[.]sh" ];
          replace = true;
        }
        {
          unit = "2-pre-vmspawn-q35@";
          patterns = [ "lib/libexec/qemu/systemd-pre-vmspawn[.]sh" ];
          replace = true;
        }
        {
          unit = "2-pre-vmspawn-microvm@";
          patterns = [ "lib/libexec/qemu/systemd-pre-vmspawn[.]sh" ];
          nixValues = [ pkgs.e2fsprogs ];
          replace = true;
        }
        {
          unit = "2-nix-vsock";
          replace = true;
        }
      ];
  };
}
