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
    cache = "/run/local/ip/lan.cache"
    reserve = "/etc/local/default/other.ip-reserve.env"

    def allocation() -> str:
        machine.wait_for_unit(unit)
        assert machine.succeed(f"stat -c %U:%G {record}").strip() == "systemd-network:systemd-network"
        return machine.succeed(f"sed -n 's/^IPV4_IF=//p' {record}").strip()

    with subtest("a conflicting reservation overrides a fresh cache"):
        machine.succeed("mkdir -p /etc/local/default", "systemctl start fixture.target")
        first = allocation()
        assert first.endswith("/24"), first
        machine.succeed(f"echo IPV4_IF={first} > {reserve}", f"systemctl restart {unit}")
        second = allocation()
        assert second.endswith("/24") and second != first, second

    with subtest("the reuse window starts at stop, even after a long uptime"):
        machine.succeed(f"rm {reserve}", f"touch -d '2 hours ago' {record}", "systemctl stop fixture.target")
        machine.wait_until_succeeds(f"test -f {cache} && test ! -e {record}")
        machine.succeed("systemctl start fixture.target")
        assert allocation() == second

    with subtest("after 60 seconds normal allocation resumes"):
        machine.succeed("systemctl stop fixture.target")
        machine.wait_until_succeeds(f"test -f {cache} && test ! -e {record}")
        machine.succeed(f"touch -d '60 seconds ago' {cache}", "systemctl start fixture.target")
        assert allocation() == first

    with subtest("a changed prefix overrides a fresh cache"):
        machine.succeed("echo IPV4_PREFIX=25 > /etc/local/default/lan.ip.env", f"systemctl restart {unit}")
        assert allocation().endswith("/25")

    with subtest("an earlier VPN allocation respects the stopped LAN during rollback"):
        lan = allocation()
        machine.succeed("systemctl stop fixture.target")
        machine.wait_until_succeeds(f"test -f {cache} && test ! -e {record}")
        allocate = "/run/current-system/sw/lib/libexec/vnet/ipalloc.sh /run/local/ip /etc/local/default"
        machine.succeed(f"{allocate} o-udp0 24 1", "systemctl start fixture.target")
        assert allocation() == lan
  '';
}
