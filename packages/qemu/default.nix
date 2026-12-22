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
        pattern = "lib/libexec/qemu/.*";
      }
      {
        inherit unit;
        pattern = "etc/local/default/([^/]+)[.]${suffix}[.]env";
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
    systemd.services = guests "vmspawn" // guests "winspawn";
  };
}
