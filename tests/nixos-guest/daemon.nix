{ pkgs, ... }:
let
  units = ../../packages/qemu/lib/systemd/system;
  conf = ../../packages/nspawn/etc/local/nspawn/conf.d;
in
{
  name = "guest-nix-daemon";
  nodes.machine = {
    boot.kernelModules = [ "vsock_loopback" ];
    nix.enable = true;
    environment = {
      systemPackages = [ pkgs.socat ];
      etc = {
        "guest-gc.sh".source = ../../packages/nspawn/lib/libexec/nspawn/gc.sh;
        "systemd/nspawn/guest.nspawn".text = builtins.replaceStrings [ "\${MACHINE}" ] [ "guest" ] (
          builtins.readFile (conf + "/0-main.nspawn") + builtins.readFile (conf + "/0-nix.nspawn")
        );
      };
    };
    systemd = {
      units = {
        "2-nix-vsock.socket".text = builtins.readFile (units + "/2-nix-vsock.socket");
        "2-nix-vsock.service".text = builtins.readFile (units + "/2-nix-vsock.service");
      };
      targets.multi-user.requires = [ "2-nix-vsock.socket" ];
    };
  };
  testScript = ''
    from json import loads

    machine.wait_for_unit("multi-user.target")
    with subtest("guest GC keeps live profiles and roots in their own namespace"):
        gc = "bash /etc/guest-gc.sh"
        for backend, instance in (("nspawn", r"spot\x2d1"), ("qemu", "spot-1")):
            root = f"/var/lib/local/{backend}"
            machine.succeed(f"mkdir -p {root}/spot-1")
            for tree in ("profiles", "gcroots"):
                base = f"/nix/var/nix/{tree}/2-systemd-{backend}"
                machine.succeed(f"mkdir -p '{base}/{instance}' {base}/gone")
        machine.succeed(f"{gc} /var/lib/local/nspawn")
        for tree in ("profiles", "gcroots"):
            base = f"/nix/var/nix/{tree}/2-systemd"
            machine.succeed(f"test -d {base}-qemu/gone")
        machine.succeed(f"{gc} /var/lib/local/qemu")
        for tree in ("profiles", "gcroots"):
            base = f"/nix/var/nix/{tree}/2-systemd"
            machine.succeed(
                rf"test -d '{base}-nspawn/spot\x2d1'",
                f"test -d {base}-qemu/spot-1",
                f"test ! -e {base}-nspawn/gone",
                f"test ! -e {base}-qemu/gone",
            )

    info = "${pkgs.nix}/bin/nix --extra-experimental-features nix-command store info --json"
    assert loads(machine.succeed(info + " --store daemon"))["trusted"] is True

    with subtest("guest root reaches the daemon through the untrusted VSOCK proxy"):
        machine.wait_for_unit("2-nix-vsock.socket")
        machine.succeed("socat UNIX-LISTEN:/run/nix-host.sock,fork VSOCK-CONNECT:1:0 >&/dev/null &")
        machine.wait_until_succeeds("test -S /run/nix-host.sock")
        result = machine.succeed(info + " --store unix:///run/nix-host.sock")
        assert loads(result)["trusted"] is False, result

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
        assert loads(result)["trusted"] is False, result
  '';
}
