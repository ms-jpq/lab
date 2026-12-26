{ pkgs, ... }:
let
  vnet = ../../packages/vnet/lib;
in
{
  name = "router-ipalloc";
  requiredFeatures.kvm = false;
  nodes.machine = {
    systemd = {
      units."1-ip-alloc@.service".text = builtins.readFile (vnet + "/systemd/system/1-ip-alloc@.service");
      targets.fixture.wants = [ "1-ip-alloc@lan.service" ];
    };
    environment.systemPackages = with pkgs; [
      (linkFarm "allocator" {
        "lib/libexec/vnet" = vnet + "/libexec/vnet";
        "bin/compare-time-swap.sh" = ../../packages/unix/bin/compare-time-swap.sh;
      })
      findutils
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

    cache = "/run/local/ip/lan.cache.env"

    def allocation() -> str:
        machine.wait_for_unit(unit)
        assert machine.succeed(f"stat -c %U:%G {record}").strip() == "systemd-network:systemd-network"
        return machine.succeed(f"cat {record}")

    def stop() -> None:
        machine.succeed("systemctl stop fixture.target")
        machine.wait_until_succeeds(f"test -f {cache} && test ! -e {record}")

    with subtest("adjacent allocations retain their requested prefixes"):
        allocator = "/run/current-system/sw/lib/libexec/vnet/ip4alloc.py"
        result = machine.succeed(f"{allocator} --reservoir 10.203.0.0/23 -- 24 24")
        assert result.splitlines() == ["10.203.0.1/24", "10.203.1.1/24"]

    with subtest("a stopped LAN reserves both networks during rollback"):
        machine.succeed(
            "mkdir -p /etc/local/default",
            "echo IPV4_RESERVE=192.168.16.0/23 > /etc/local/default/vnet.ip-reserve.env",
            "systemctl start fixture.target",
        )
        first = allocation()
        lan = dict(line.split("=", 1) for line in first.splitlines())
        machine.succeed(f"touch -d '2 hours ago' {record}")
        stop()
        allocate = "/run/current-system/sw/lib/libexec/vnet/ipalloc.sh /run/local/ip /etc/local/default"
        result = machine.succeed(f"HOSTNAME=$(hostname) {allocate} o-udp0 192.168.16.0/23 24 1")
        vpn = dict(line.split("=", 1) for line in result.splitlines())
        assert {vpn["IPV4_NET"], lan["IPV4_NET"]} == {"192.168.16.0/24", "192.168.17.0/24"}
        machine.fail(f"HOSTNAME=$(hostname) {allocate} o-tcp0 192.168.16.0/23 24 1")
        assert vpn["IPV6_NET"] != lan["IPV6_NET"]

    with subtest("a fresh cache restores the entire record"):
        machine.succeed("echo IPV4_PREFIX=25 > /etc/local/default/lan.ip.env", "systemctl start fixture.target")
        assert allocation() == first

    with subtest("after 60 seconds the new prefix and reservations apply"):
        stop()
        machine.succeed(
            "echo IPV4_RESERVE=192.168.16.0/22 > /etc/local/default/vnet.ip-reserve.env",
            f"echo IPV4_IF={lan['IPV4_IF']} > {reserve}",
            f"touch -d '60 seconds ago' {cache}",
        )
        machine.succeed("systemctl start fixture.target")
        second = dict(line.split("=", 1) for line in allocation().splitlines())
        assert second["IPV4_PREFIX"] == "25"
        assert second["IPV4_ADDR"] != lan["IPV4_ADDR"]
  '';
}
