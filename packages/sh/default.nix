{ pkgs, vars, ... }:
let
  inherit (vars) shellrc;
  posix = shellrc + "/layers/posix/home";
  ubuntu = shellrc + "/layers/ubuntu/root";
in
{
  out = pkgs.linkFarm "sh" {
    "!default.nix" = ./default.nix;
    "bin/!c.sh" = shellrc + "/zsh/iso/bin/c.sh";
    "bin/!denv" = pkgs.writeScript "denv" (
      builtins.replaceStrings [ "/usr/bin/python3" ] [ "python3" ] (
        builtins.readFile (shellrc + "/zsh/dev/bin/denv.py")
      )
    );
    "etc/xdg/bat/!config" = posix + "/.config/bat/config";
    "etc/xdg/bottom/!bottom.toml" = posix + "/.config/bottom/bottom.toml";
    "etc/xdg/yazi/!yazi.toml" = posix + "/.config/yazi/yazi.toml";

    "lib/libexec/qemu/!cloud-init" = posix + "/.local/opt/qemu/cloud-init";
    "lib/libexec/qemu/libexec/!cloud-init.sh" = posix + "/.local/opt/qemu/libexec/cloud-init.sh";
    "lib/libexec/qemu/libexec/!ip64alloc.sh" = posix + "/.local/opt/qemu/libexec/ip64alloc.sh";
    "lib/libexec/qemu/libexec/!pprint.sh" = posix + "/.local/opt/qemu/libexec/pprint.sh";

    "etc/ssh/!sshd_config.d" = ubuntu + "/etc/ssh/sshd_config.d";
    "lib/sysctl.d/!50-tcp-congestion.conf" = ubuntu + "/usr/local/lib/sysctl.d/50-tcp-congestion.conf";
    "lib/systemd/resolved.conf.d/!0-override.conf" =
      ubuntu + "/usr/local/lib/systemd/resolved.conf.d/0-override.conf";
    "lib/systemd/system/systemd-tmpfiles-clean.timer.d/!0-override.conf" =
      ubuntu + "/usr/local/lib/systemd/system/systemd-tmpfiles-clean.timer.d/0-override.conf";
    "lib/systemd/timesyncd.conf.d/!0-override.conf" =
      ubuntu + "/usr/local/lib/systemd/timesyncd.conf.d/0-override.conf";
    "lib/systemd/user/systemd-tmpfiles-clean.timer.d/!0-override.conf" =
      ubuntu + "/usr/local/lib/systemd/user/systemd-tmpfiles-clean.timer.d/0-override.conf";
  };
}
