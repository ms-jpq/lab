{ pkgs, ... }:
let
  units = ../../packages/qemu/lib/systemd/system;
  conf = ../../packages/nspawn/etc/local/nspawn/conf.d;
in
{
  name = "guest-nix-daemon";
  requiredFeatures.kvm = false;
  nodes.machine = {
    boot.kernelModules = [ "vsock_loopback" ];
    nix.enable = true;
    environment.systemPackages = [
      pkgs.socat
      (pkgs.linkFarm "guest-init" { "share/nixos-guest/container/init" = "${pkgs.coreutils}/bin/true"; })
    ];
    environment.pathsToLink = [ "/share/nixos-guest" ];
    systemd.units = {
      "2-nix-vsock.socket".text = builtins.readFile (units + "/2-nix-vsock.socket");
      "2-nix-vsock.service".text = builtins.readFile (units + "/2-nix-vsock.service");
    };
    systemd.targets.multi-user.requires = [ "2-nix-vsock.socket" ];
    environment.etc."systemd/nspawn/guest.nspawn".text =
      builtins.replaceStrings [ "\${MACHINE}" ] [ "guest" ]
        (builtins.readFile (conf + "/0-main.nspawn") + builtins.readFile (conf + "/0-nix.nspawn"));
  };
  testScript = ''
    import json

    machine.wait_for_unit("multi-user.target")
    info = "${pkgs.nix}/bin/nix --extra-experimental-features nix-command store info --json"
    assert json.loads(machine.succeed(info + " --store daemon"))["trusted"] is True

    with subtest("microVM root reaches the daemon through the untrusted VSOCK proxy"):
        machine.wait_for_unit("2-nix-vsock.socket")
        machine.succeed("socat UNIX-LISTEN:/run/nix-host.sock,fork VSOCK-CONNECT:1:0 >&/dev/null &")
        machine.wait_until_succeeds("test -S /run/nix-host.sock")
        result = machine.succeed(info + " --store unix:///run/nix-host.sock")
        assert json.loads(result)["trusted"] is False, result

    with subtest("nspawn root is untrusted through the shared daemon socket"):
        machine.succeed(
            "mkdir -p /var/lib/machines/guest/{usr,etc} /nix/var/nix/{profiles,gcroots}/2-systemd-nspawn/guest",
            "cp /etc/os-release /var/lib/machines/guest/etc/os-release",
            "ip link add v-guest type bridge",
            "ip link set v-guest up",
        )
        result = machine.succeed(
            "systemd-nspawn --quiet --console=pipe --register=no --settings=override --machine=guest "
            f"--directory=/var/lib/machines/guest {info}"
        )
        assert json.loads(result)["trusted"] is False, result
  '';
}
