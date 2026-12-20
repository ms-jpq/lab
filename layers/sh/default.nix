{ pkgs, ... }:
let
  inherit (import ../../libexec/tools.nix) sh;
  posix = sh + "/layers/posix/home";
  ubuntu = sh + "/layers/ubuntu/root";
  copy =
    files:
    pkgs.runCommand "layer-sh" { src = pkgs.linkFarm "shellrc" files; } ''
      set -Eeuo pipefail
      shopt -s inherit_errexit dotglob nullglob extglob failglob globstar

      cp --recursive --dereference -- "$src" "$out"
    '';
in
{
  out = copy {
    "default.nix" = ./default.nix;
    "root/.config/bat/config" = posix + "/.config/bat/config";
    "root/.config/bottom/bottom.toml" = posix + "/.config/bottom/bottom.toml";
    "root/.config/yazi/yazi.toml" = posix + "/.config/yazi/yazi.toml";
    "root/.local/bin/c.sh" = sh + "/zsh/iso/bin/c.sh";

    "etc/local/qemu/cloud-init" = posix + "/.local/opt/qemu/cloud-init";
    "etc/local/qemu/libexec/cloud-init.sh" = posix + "/.local/opt/qemu/libexec/cloud-init.sh";
    "etc/local/qemu/libexec/ip64alloc.sh" = posix + "/.local/opt/qemu/libexec/ip64alloc.sh";
    "etc/local/qemu/libexec/pprint.sh" = posix + "/.local/opt/qemu/libexec/pprint.sh";

    "etc/ssh/sshd_config.d" = ubuntu + "/etc/ssh/sshd_config.d";
    "etc/sysctl.d/50-tcp-congestion.conf" = ubuntu + "/usr/local/lib/sysctl.d/50-tcp-congestion.conf";
    "etc/systemd/resolved.conf.d/0-override.conf" =
      ubuntu + "/usr/local/lib/systemd/resolved.conf.d/0-override.conf";
    "etc/systemd/system/systemd-tmpfiles-clean.timer.d/0-override.conf" =
      ubuntu + "/usr/local/lib/systemd/system/systemd-tmpfiles-clean.timer.d/0-override.conf";
    "etc/systemd/timesyncd.conf.d/0-override.conf" =
      ubuntu + "/usr/local/lib/systemd/timesyncd.conf.d/0-override.conf";
    "etc/systemd/user/systemd-tmpfiles-clean.timer.d/0-override.conf" =
      ubuntu + "/usr/local/lib/systemd/user/systemd-tmpfiles-clean.timer.d/0-override.conf";
  };
}
