pkgs:
let
  defaults = "z-0-defaults.conf";
  exceptions =
    scope: services:
    pkgs.lib.genAttrs (map (name: "lib/systemd/${scope}/${name}.service.d/${defaults}") services) (
      _: "/dev/null"
    );

  userServices = [
    "dbus-broker"
    "nixos-activation"
  ];

  loginSessionsAndRecovery = [
    "console-getty"
    "container-getty@"
    "debug-shell"
    "emergency"
    "getty@"
    "rescue"
    "serial-getty@"
    "sshd"
    "sshd-vsock@"
    "sshd@"
    "user-runtime-dir@"
    "user@"
  ];

  hostSetupAndMaintenance = [
    "generate-shutdown-ramfs"
    "kmod-static-nodes"
    "logrotate"
    "nixos-rebuild-switch-to-configuration"
    "nixos-upgrade"
    "post-boot"
    "prepare-kexec"
    "sshd-keygen"
    "suid-sgid-wrappers"
  ];
in
pkgs.linkFarm "service-sandbox" (
  exceptions "user" userServices
  // exceptions "system" (loginSessionsAndRecovery ++ hostSetupAndMaintenance)
)
