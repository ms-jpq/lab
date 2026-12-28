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
          "etc/local/qemu/tmpfiles[.]d/${suffix}[.]conf"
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
        unit = "1-vtap-qemu@";
        patterns = [
          "etc/local/vnet/@TAP[.]netdev"
          "etc/local/vnet/@TAP[.]network"
          "etc/local/qemu/@TAP[.]netdev[.]d/0-overrides[.]conf"
        ];
        replace = true;
      }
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
    users.groups.qemu = { };
    users.users.qemu = {
      isSystemUser = true;
      group = "qemu";
    };

    environment = {
      systemPackages = with pkgs; [
        e2fsprogs
        OVMF.fd
        qemu
        swtpm
        virtiofsd
      ];

      pathsToLink = [
        "/FV"
        "/share/qemu/firmware"
      ];
    };
    systemd = {
      additionalUpstreamSystemUnits = [ "systemd-vmspawn@.service" ];
      packages = [
        (pkgs.linkFarm "winspawn-units" {
          "lib/systemd/system/systemd-winspawn@.service" =
            "${config.systemd.package}/example/systemd/system/systemd-vmspawn@.service";
        })
      ];
    };
  };
}
