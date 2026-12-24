{ pkgs, ... }:
let
  vnet = ../../packages/vnet/lib;
in
{
  name = "router-ipalloc";
  requiredFeatures.kvm = false;
  nodes.machine = {
    systemd.units."1-ip-alloc@.service".text = builtins.readFile (
      vnet + "/systemd/system/1-ip-alloc@.service"
    );
    systemd.targets.fixture.wants = [ "1-ip-alloc@lan.service" ];
    environment.systemPackages = with pkgs; [
      (linkFarm "allocator" { "lib/libexec/vnet" = vnet + "/libexec/vnet"; })
      b3sum
      ipcalc
      iproute2
      jq
      moreutils
      perl
      python3
      util-linux
    ];
  };

  testScript = ''
    machine.wait_for_unit("multi-user.target")
    unit = "1-ip-alloc@lan.service"
    record = "/run/local/ip/lan.env"
    reserve = "/etc/local/default/other.ip-reserve.env"

    def allocation() -> str:
        machine.wait_for_unit(unit)
        assert machine.succeed(f"stat -c %U:%G {record}").strip() == "systemd-network:systemd-network"
        return machine.succeed(f"sed -n 's/^IPV4_IF=//p' {record}").strip()

    with subtest("allocation respects reserved networks"):
        machine.succeed("mkdir -p /etc/local/default", "systemctl start fixture.target")
        first = allocation()
        assert first.endswith("/24"), first
        machine.succeed(f"echo IPV4_IF={first} > {reserve}", f"systemctl restart {unit}")
        second = allocation()
        assert second.endswith("/24") and second != first, second

    with subtest("a changed prefix takes effect on restart"):
        machine.succeed("echo IPV4_PREFIX=25 > /etc/local/default/lan.ip.env", f"systemctl restart {unit}")
        assert allocation().endswith("/25")
  '';
}
